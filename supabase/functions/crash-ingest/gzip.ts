// Request body reading with the plan 4.5 limits, enforced while streaming and
// before anything is parsed: at most 1 MB on the wire, at most 4 MB after
// gzip decompression.
//
// Decompression-bomb safety: `DecompressionStream` turns each written chunk
// into output eagerly, so the compressed bytes are fed in 1 KiB slices (at
// most ~1 MiB of output each, deflate's ratio being ~1032:1), and the output is
// counted chunk by chunk and abandoned as soon as it passes the cap.

export const MAX_WIRE_BYTES = 1024 * 1024;
export const MAX_DECODED_BYTES = 4 * 1024 * 1024;
const SLICE_BYTES = 1024;

// Early answers (413, 401, 405, ...) are only delivered by the Supabase
// gateway once the request body has been consumed (seen in production: a
// 413 sent after 1 MiB of a 1.2 MB body never reached the client, which
// timed out). So every early answer first reads and discards the rest of the
// body, up to DRAIN_LIMIT_BYTES in total and DRAIN_DEADLINE_MS; past either
// the stream is cancelled and the answer goes anyway. Chunks are dropped as
// they arrive, so memory stays at one chunk.
export const DRAIN_LIMIT_BYTES = 8 * 1024 * 1024;
export const DRAIN_DEADLINE_MS = 10_000;

export interface DrainResult {
  /** Bytes read and dropped. */
  drained: number;
  /** The body ended normally (false: cancelled at a limit, or it failed). */
  complete: boolean;
}

/** Reads and discards what is left of `reader`, within the drain limits. */
export async function drainReader(
  reader: ReadableStreamDefaultReader<Uint8Array>,
  alreadyRead = 0,
  limit = DRAIN_LIMIT_BYTES,
  deadlineMs = DRAIN_DEADLINE_MS,
): Promise<DrainResult> {
  let total = alreadyRead;
  let timer: ReturnType<typeof setTimeout> | undefined;
  const deadline = new Promise<"deadline">((resolve) => {
    timer = setTimeout(() => resolve("deadline"), deadlineMs);
  });
  try {
    while (total <= limit) {
      const next = await Promise.race([reader.read(), deadline]);
      if (next === "deadline") break;
      if (next.done) return { drained: total - alreadyRead, complete: true };
      total += next.value.byteLength;
    }
  } catch {
    return { drained: total - alreadyRead, complete: false };
  } finally {
    clearTimeout(timer);
  }
  await reader.cancel().catch(() => {});
  return { drained: total - alreadyRead, complete: false };
}

/** Drains a request body before an early answer (see DRAIN_LIMIT_BYTES). */
export async function drainBody(
  req: Request,
  limit = DRAIN_LIMIT_BYTES,
  deadlineMs = DRAIN_DEADLINE_MS,
): Promise<DrainResult> {
  if (req.body === null || req.bodyUsed) return { drained: 0, complete: true };
  const declared = Number(req.headers.get("content-length") ?? "NaN");
  const reader = req.body.getReader();
  if (Number.isFinite(declared) && declared > limit) {
    // It can't finish within the limit: don't read 8 MiB first.
    await reader.cancel().catch(() => {});
    return { drained: 0, complete: false };
  }
  return await drainReader(reader, 0, limit, deadlineMs);
}

export class BodyError extends Error {
  constructor(readonly status: 400 | 413, readonly code: string) {
    super(code);
    this.name = "BodyError";
  }
}

export interface BodyLimits {
  maxWire?: number;
  maxDecoded?: number;
}

/** Reads at most `max` bytes of the stream; throws 413 past it. */
export async function readCapped(
  stream: ReadableStream<Uint8Array> | null,
  max: number,
): Promise<Uint8Array<ArrayBuffer>> {
  if (stream === null) return new Uint8Array(0);
  const reader = stream.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > max) {
        chunks.length = 0;
        // Answer only once the rest is consumed (bounded), see above.
        await drainReader(reader, total);
        throw new BodyError(413, "too_large");
      }
      chunks.push(value);
    }
  } catch (error) {
    if (error instanceof BodyError) throw error;
    await reader.cancel().catch(() => {});
    throw new BodyError(400, "unreadable_body");
  }
  return concat(chunks, total);
}

export function isGzip(bytes: Uint8Array): boolean {
  return bytes.length >= 2 && bytes[0] === 0x1f && bytes[1] === 0x8b;
}

/** Gunzips `input`, throwing 413 as soon as the output passes `max` bytes. */
export async function gunzipCapped(
  input: Uint8Array<ArrayBuffer>,
  max: number,
): Promise<Uint8Array<ArrayBuffer>> {
  const stream = new DecompressionStream("gzip");
  const writer = stream.writable.getWriter();
  const reader = stream.readable.getReader();
  let writeFailed = false;
  const writing = (async () => {
    try {
      for (let i = 0; i < input.length; i += SLICE_BYTES) {
        await writer.write(
          input.subarray(i, Math.min(i + SLICE_BYTES, input.length)),
        );
      }
      await writer.close();
    } catch {
      writeFailed = true;
    }
  })();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > max) throw new BodyError(413, "too_large_decompressed");
      chunks.push(value);
    }
  } catch (error) {
    await reader.cancel().catch(() => {});
    await writer.abort().catch(() => {});
    await writing;
    if (error instanceof BodyError) throw error;
    throw new BodyError(400, "invalid_gzip");
  }
  await writing;
  if (writeFailed) throw new BodyError(400, "invalid_gzip");
  return concat(chunks, total);
}

/**
 * The decoded request body. A body that starts with the gzip magic bytes is
 * decompressed whatever the headers say; a body labelled gzip that isn't (a
 * proxy already decoded it) is read as it is.
 */
export async function readRequestBody(
  req: Request,
  limits: BodyLimits = {},
): Promise<Uint8Array<ArrayBuffer>> {
  const maxWire = limits.maxWire ?? MAX_WIRE_BYTES;
  const maxDecoded = limits.maxDecoded ?? MAX_DECODED_BYTES;
  const declared = req.headers.get("content-length");
  if (declared !== null) {
    const length = Number(declared);
    if (Number.isFinite(length) && length > maxWire) {
      await drainBody(req);
      throw new BodyError(413, "too_large");
    }
  }
  const wire = await readCapped(req.body, maxWire);
  return isGzip(wire) ? await gunzipCapped(wire, maxDecoded) : wire;
}

function concat(chunks: Uint8Array[], total: number): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    out.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return out;
}
