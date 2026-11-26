// Validation and normalization for crash-ingest (plan sections 4.1, 4.5, 4.7).
//
// The envelope rules mirror `validateEnvelope()` in
// `lib/core/diagnostics/diagnostic_event.dart` and are pinned by
// `tools/crash/fixtures/envelopes/{valid,invalid}`. A rejection here is
// `permanent: true` (the client deletes the file), so only fixture-proven
// malformations are rejected. Unknown fields and newer schema versions are
// accepted and stored.

import { capText, scrubTree } from "./scrub.ts";

export const ENVELOPE_SCHEMA = 2;
export const MAX_ENVELOPE_BYTES = 128 * 1024;
/**
 * The client measures `utf8.encode(jsonEncode(json))`; `JSON.stringify` can
 * be a little longer (it escapes lone surrogates, for one). The slack keeps an
 * event the client accepted from being rejected here for a few bytes.
 */
export const ENVELOPE_SIZE_SLACK = 4 * 1024;

export const KINDS = new Set([
  "native_crash",
  "dotnet_crash",
  "jvm_crash",
  "ns_exception",
  "anr",
  "oom",
  "native_handled",
  "watchdog",
  "hang",
  "abnormal_exit",
  "flutter_ui_error",
  "dart_error",
  "background_error",
  "handled",
]);
export const SEVERITIES = new Set([
  "fatal",
  "ui",
  "error",
  "hang",
  "handled",
  "benign",
]);
export const PLATFORMS = new Set([
  "android",
  "ios",
  "macos",
  "windows",
  "linux",
  "web",
]);

const uuidPattern =
  /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;
const fingerprintPattern = /^[0-9a-f]{40}$/;

export type Json = null | boolean | number | string | Json[] | {
  [key: string]: Json;
};
export type JsonObject = { [key: string]: Json };

export function isObject(value: unknown): value is JsonObject {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

export function isUuid(value: unknown): value is string {
  return typeof value === "string" && uuidPattern.test(value);
}

export function utf8Length(text: string): number {
  return new TextEncoder().encode(text).length;
}

// ---------------------------------------------------------------------------
// Dart `DateTime.tryParse` (sdk/lib/core/date_time.dart): the same grammar,
// out-of-range components overflow into the next one, and a result outside
// +-8.64e15 ms is invalid. Without a zone Dart reads local time; the server
// has no local zone, so it reads UTC.
// ---------------------------------------------------------------------------

const dartDate = new RegExp(
  String.raw`^([+-]?\d{4,6})-?(\d\d)-?(\d\d)` +
    String.raw`(?:[ T](\d\d)(?::?(\d\d)(?::?(\d\d)(?:[.,](\d+))?)?)?` +
    String.raw`( ?[zZ]| ?([-+])(\d\d)(?::?(\d\d))?)?)?$`,
);

/** Milliseconds since the epoch, or null when Dart's `tryParse` would fail. */
export function parseDartDate(text: string): number | null {
  const m = dartDate.exec(text);
  if (m === null) return null;
  const num = (
    s: string | undefined,
  ) => (s === undefined ? 0 : parseInt(s, 10));
  const years = parseInt(m[1], 10);
  const month = num(m[2]);
  const day = num(m[3]);
  const hour = num(m[4]);
  let minute = num(m[5]);
  const second = num(m[6]);
  let ms = 0;
  if (m[7] !== undefined) {
    ms = Math.floor(parseInt((m[7] + "000").slice(0, 3), 10));
  }
  if (m[8] !== undefined && m[9] !== undefined) {
    const sign = m[9] === "-" ? -1 : 1;
    minute -= sign * (num(m[11]) + 60 * num(m[10]));
  }
  const date = new Date(0);
  date.setUTCFullYear(years, month - 1, day);
  date.setUTCHours(hour, minute, second, ms);
  const value = date.getTime();
  return Number.isFinite(value) ? value : null;
}

// ---------------------------------------------------------------------------
// Envelopes
// ---------------------------------------------------------------------------

export interface Problem {
  reason: string;
  permanent: boolean;
}

function problem(reason: string): Problem {
  return { reason, permanent: true };
}

/** `null` when the envelope is acceptable. Same order as the Dart validator. */
export function validateEnvelope(
  json: unknown,
  serializedBytes?: number,
): Problem | null {
  if (!isObject(json)) return problem("not_an_object");
  const schema = json.schema;
  if (
    typeof schema !== "number" || !Number.isInteger(schema) ||
    schema < ENVELOPE_SCHEMA
  ) {
    return problem("invalid:schema");
  }
  if (!isUuid(json.event_id)) return problem("invalid:event_id");
  const fingerprint = json.fingerprint;
  if (
    typeof fingerprint !== "string" || !fingerprintPattern.test(fingerprint)
  ) {
    return problem("invalid:fingerprint");
  }
  if (typeof json.kind !== "string" || !KINDS.has(json.kind)) {
    return problem("invalid:kind");
  }
  if (typeof json.severity !== "string" || !SEVERITIES.has(json.severity)) {
    return problem("invalid:severity");
  }
  if (typeof json.title !== "string" || json.title.length === 0) {
    return problem("missing:title");
  }
  for (const field of ["occurred_at", "captured_at"]) {
    const value = json[field];
    if (typeof value !== "string" || parseDartDate(value) === null) {
      return problem(`invalid:${field}`);
    }
  }
  const app = json.app;
  if (!isObject(app)) return problem("missing:app");
  if (typeof app.channel !== "string" || app.channel.length === 0) {
    return problem("missing:app.channel");
  }
  const installId = app.install_id;
  if (installId !== null && installId !== undefined && !isUuid(installId)) {
    return problem("invalid:app.install_id");
  }
  const device = json.device;
  if (!isObject(device)) return problem("missing:device");
  if (typeof device.platform !== "string" || !PLATFORMS.has(device.platform)) {
    return problem("invalid:device.platform");
  }
  const bytes = serializedBytes ?? utf8Length(JSON.stringify(json));
  if (bytes > MAX_ENVELOPE_BYTES + ENVELOPE_SIZE_SLACK) {
    return problem("too_large");
  }
  return null;
}

function str(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length === 0 ? null : capText(trimmed, max);
}

function int(value: unknown, min: number, max: number): number | null {
  if (typeof value !== "number" || !Number.isInteger(value)) return null;
  if (value < min || value > max) return null;
  return value;
}

function clampInt(
  value: unknown,
  min: number,
  max: number,
  fallback: number,
): number {
  if (typeof value !== "number" || !Number.isFinite(value)) return fallback;
  return Math.min(max, Math.max(min, Math.trunc(value)));
}

const INT32_MAX = 2147483647;
const EARLIEST = Date.UTC(2000, 0, 1);

/**
 * The time stored in `occurred_at`. A device clock far off (before 2000 or
 * more than a day ahead) would still be a valid Dart date, but makes the
 * column useless or overflows Postgres: those fall back to the server time.
 * The original string stays in the payload.
 */
export function storedOccurredAt(text: string, nowMs: number): string {
  const ms = parseDartDate(text);
  if (ms === null || ms < EARLIEST || ms > nowMs + 86_400_000) {
    return new Date(nowMs).toISOString();
  }
  return new Date(ms).toISOString();
}

export interface EventArgs extends JsonObject {
  event_id: string;
  fingerprint: string;
  fingerprint_version: number | null;
  fingerprint_prev: string | null;
  kind: string;
  severity: string;
  title: string;
  culprit: string | null;
  occurred_at: string;
  platform: string;
  app_version: string | null;
  build: number | null;
  build_source: string;
  channel: string;
  os_version: string | null;
  device_model: string | null;
  install_id: string | null;
  session_id: string | null;
  user_perceptible: boolean | null;
  occurrences: number;
  tags: string[];
  payload: JsonObject;
  payload_bytes: number;
}

/**
 * Scrubs a validated envelope again (plan 4.4) and extracts the columns the
 * `crash_ingest_event` RPC stores. Lengths are capped, never rejected.
 */
export function normalizeEvent(envelope: JsonObject, nowMs: number): {
  args: EventArgs;
  scrubRules: string[];
} {
  const fired = new Set<string>();
  const scrubbed = scrubTree(envelope, fired) as JsonObject;
  if (fired.size > 0) scrubbed.scrubbed_server = [...fired].sort();
  const app = scrubbed.app as JsonObject;
  const device = scrubbed.device as JsonObject;
  const process = isObject(scrubbed.process) ? scrubbed.process : {};
  const prev = envelope.fingerprint_prev;
  const tags = Array.isArray(scrubbed.tags)
    ? [
      ...new Set(scrubbed.tags.filter((t): t is string =>
        typeof t === "string" && t.length > 0
      )),
    ]
      .slice(0, 20)
      .map((t) =>
        capText(t, 40)
      )
    : [];
  const payloadText = JSON.stringify(scrubbed);
  const args: EventArgs = {
    event_id: (envelope.event_id as string).toLowerCase(),
    fingerprint: envelope.fingerprint as string,
    fingerprint_version: int(envelope.fingerprint_version, 0, 1000),
    fingerprint_prev: typeof prev === "string" && fingerprintPattern.test(prev)
      ? prev
      : null,
    kind: envelope.kind as string,
    severity: envelope.severity as string,
    title: capText(scrubbed.title as string, 500),
    culprit: str(scrubbed.culprit, 500),
    occurred_at: storedOccurredAt(envelope.occurred_at as string, nowMs),
    platform: device.platform as string,
    app_version: str(app.version, 64),
    build: int(app.build, 0, INT32_MAX),
    build_source: str(app.build_source, 32) ?? "unknown",
    channel: capText(app.channel as string, 64),
    os_version: str(device.os_version, 64),
    device_model: str(device.model_identifier, 128) ?? str(device.model, 128),
    install_id: isUuid(app.install_id)
      ? (app.install_id as string).toLowerCase()
      : null,
    session_id: isUuid(app.session_id)
      ? (app.session_id as string).toLowerCase()
      : null,
    user_perceptible: typeof process.user_perceptible === "boolean"
      ? process.user_perceptible
      : null,
    occurrences: clampInt(envelope.occurrences, 1, 10000, 1),
    tags,
    payload: scrubbed,
    payload_bytes: utf8Length(payloadText),
  };
  return { args, scrubRules: [...fired].sort() };
}

// ---------------------------------------------------------------------------
// counts[] entries: {event_id, add, batch_seq}. `add` is the running total for
// this batch_seq (the client grows the same file until it is acknowledged),
// so the server applies only the part it hasn't applied yet.
// ---------------------------------------------------------------------------

export interface CountsArgs extends JsonObject {
  event_id: string;
  batch_seq: string;
  add: number;
}

export function validateCounts(
  json: unknown,
): { id: string | null; problem?: Problem; args?: CountsArgs } {
  if (!isObject(json)) return { id: null, problem: problem("not_an_object") };
  const id = typeof json.batch_seq === "string"
    ? capText(json.batch_seq, 200)
    : null;
  if (id === null || id.length === 0 || id.length > 64) {
    return { id, problem: problem("invalid:batch_seq") };
  }
  if (!isUuid(json.event_id)) {
    return { id, problem: problem("invalid:event_id") };
  }
  const add = json.add;
  if (typeof add !== "number" || !Number.isInteger(add) || add < 1) {
    return { id, problem: problem("invalid:add") };
  }
  return {
    id,
    args: {
      event_id: (json.event_id as string).toLowerCase(),
      batch_seq: id,
      add: Math.min(add, 100000),
    },
  };
}

// ---------------------------------------------------------------------------
// feedback[] entries: {feedback_id, event_id, message, contact_email?, created_at}.
// The message is what the person typed to us on purpose; like the client, the
// server stores it as written (capped), not scrubbed.
// ---------------------------------------------------------------------------

export interface FeedbackArgs extends JsonObject {
  feedback_id: string;
  event_id: string;
  message: string;
  contact_email: string | null;
}

export function validateFeedback(
  json: unknown,
): { id: string | null; problem?: Problem; args?: FeedbackArgs } {
  if (!isObject(json)) return { id: null, problem: problem("not_an_object") };
  const raw = json.feedback_id;
  const id = typeof raw === "string" ? capText(raw, 200) : null;
  if (!isUuid(raw)) return { id, problem: problem("invalid:feedback_id") };
  if (!isUuid(json.event_id)) {
    return { id, problem: problem("invalid:event_id") };
  }
  const message = typeof json.message === "string" ? json.message.trim() : "";
  if (message.length === 0) return { id, problem: problem("missing:message") };
  const email = typeof json.contact_email === "string"
    ? json.contact_email.trim()
    : "";
  return {
    id,
    args: {
      feedback_id: (raw as string).toLowerCase(),
      event_id: (json.event_id as string).toLowerCase(),
      message: capText(message, 4000),
      contact_email: email.length === 0 ? null : capText(email, 320),
    },
  };
}

// ---------------------------------------------------------------------------
// health (plan 4.6): one heartbeat per request at most.
// ---------------------------------------------------------------------------

export interface HealthArgs extends JsonObject {
  install_id: string | null;
  day: string;
  build: number | null;
  previous_build: number | null;
  platform: string;
  channel: string;
  sessions: number;
  foreground_sessions: number;
  crashed_sessions: number;
  ui_error_sessions: number;
  exit_counts: JsonObject | null;
  pipeline: JsonObject | null;
}

const dayPattern = /^(\d{4})-(\d{2})-(\d{2})$/;
const EARLIEST_DAY = "2020-01-01";

/**
 * A request-size bound only: entries are kept in order while the object
 * stays within `maxBytes` of JSON text. The database fits what it stores to
 * the configured sizes itself (crash.fit_object: known keys first, and it
 * records how many keys it dropped), measuring jsonb text, so the two can't
 * disagree about a size.
 */
function boundedObject(value: unknown, maxBytes: number): JsonObject | null {
  if (!isObject(value)) return null;
  const scrubbed = scrubTree(value, new Set()) as JsonObject;
  if (utf8Length(JSON.stringify(scrubbed)) <= maxBytes) return scrubbed;
  const out: JsonObject = {};
  let used = 2;
  for (const [key, item] of Object.entries(scrubbed)) {
    const size = utf8Length(JSON.stringify(key)) +
      utf8Length(JSON.stringify(item)) + 2;
    if (used + size > maxBytes) continue;
    out[key] = item;
    used += size;
  }
  return out;
}

export function validateHealth(
  json: unknown,
  nowMs: number,
): { problem?: Problem; args?: HealthArgs } {
  if (!isObject(json)) return { problem: problem("invalid:health") };
  const day = json.day;
  const m = typeof day === "string" ? dayPattern.exec(day) : null;
  if (m === null) return { problem: problem("invalid:health.day") };
  const parsed = Date.UTC(+m[1], +m[2] - 1, +m[3]);
  const canonical = new Date(parsed).toISOString().slice(0, 10);
  const latest = new Date(nowMs + 2 * 86_400_000).toISOString().slice(0, 10);
  if (canonical !== day || day < EARLIEST_DAY || day > latest) {
    return { problem: problem("invalid:health.day") };
  }
  const installId = json.install_id;
  if (installId !== null && installId !== undefined && !isUuid(installId)) {
    return { problem: problem("invalid:health.install_id") };
  }
  if (typeof json.platform !== "string" || !PLATFORMS.has(json.platform)) {
    return { problem: problem("invalid:health.platform") };
  }
  if (typeof json.channel !== "string" || json.channel.trim().length === 0) {
    return { problem: problem("missing:health.channel") };
  }
  const sessions = json.sessions;
  if (
    typeof sessions !== "number" || !Number.isInteger(sessions) || sessions < 0
  ) {
    return { problem: problem("invalid:health.sessions") };
  }
  const count = (v: unknown) => clampInt(v, 0, 100000, 0);
  return {
    args: {
      install_id: isUuid(installId) ? installId.toLowerCase() : null,
      day,
      build: int(json.build, 0, INT32_MAX),
      previous_build: int(json.previous_build, 0, INT32_MAX),
      platform: json.platform,
      channel: capText(json.channel.trim(), 64),
      sessions: Math.min(sessions, 100000),
      foreground_sessions: count(json.foreground_sessions),
      crashed_sessions: count(json.crashed_sessions),
      ui_error_sessions: count(json.ui_error_sessions),
      exit_counts: boundedObject(json.exit_counts, 8192),
      pipeline: boundedObject(json.pipeline, 8192),
    },
  };
}

/** Depth of a parsed JSON value, iteratively (a hostile body can't overflow the stack). */
export function jsonDepthExceeds(value: unknown, limit: number): boolean {
  const stack: Array<[unknown, number]> = [[value, 0]];
  while (stack.length > 0) {
    const [node, depth] = stack.pop()!;
    if (node === null || typeof node !== "object") continue;
    if (depth >= limit) return true;
    const children = Array.isArray(node) ? node : Object.values(node as object);
    for (const child of children) {
      if (child !== null && typeof child === "object") {
        stack.push([child, depth + 1]);
      }
    }
  }
  return false;
}
