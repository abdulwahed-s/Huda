export const MAX_WIRE_BYTES = 1024 * 1024;
export const MAX_DECODED_BYTES = 4 * 1024 * 1024;
const SLICE_BYTES = 1024;

export const DRAIN_LIMIT_BYTES = 8 * 1024 * 1024;
export const DRAIN_DEADLINE_MS = 10_000;

export interface DrainResult {
  drained: number;
  complete: boolean;
}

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

export async function drainBody(
  req: Request,
  limit = DRAIN_LIMIT_BYTES,
  deadlineMs = DRAIN_DEADLINE_MS,
): Promise<DrainResult> {
  if (req.body === null || req.bodyUsed) return { drained: 0, complete: true };
  const declared = Number(req.headers.get("content-length") ?? "NaN");
  const reader = req.body.getReader();
  if (Number.isFinite(declared) && declared > limit) {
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
