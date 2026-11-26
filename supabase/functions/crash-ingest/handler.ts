// The crash-ingest request handler (plan section 5, Phase 3 item 2), with its
// dependencies injected so the Deno tests can run it without a network.
//
// Contract (tools/crash/fixtures/README.md, lib/core/diagnostics/sender.dart):
//   POST {schema, events: [...], counts?: [...], feedback?: [...], health?: {...}}
//   gzip or plain; `apikey` (or `Authorization: Bearer`) is the anon key or
//   another configured client key.
//   200 {accepted: [ids], rejected: [{id, reason, permanent}], health?, config?}
//   ids: events by event_id, counts by batch_seq, feedback by feedback_id.
// Only malformed items (fixture-proven) and per-install / per-event cap hits
// are `permanent: true`. Everything else the server can't store now (database
// errors, a spent global budget, the size breaker) is retryable, so neither a
// bad deploy nor an abuser can delete a fleet's queue. Counts and feedback for
// an event the server doesn't have are accepted (parked / stored unlinked).

import { BodyError, drainBody, readRequestBody } from "./gzip.ts";
import type { Rpc } from "./rpc.ts";
import { sanitizeTree } from "./sanitize.ts";
import {
  isObject,
  isUuid,
  jsonDepthExceeds,
  type JsonObject,
  normalizeEvent,
  utf8Length,
  validateCounts,
  validateEnvelope,
  validateFeedback,
  validateHealth,
} from "./validate.ts";

export const MAX_EVENTS = 20;
export const MAX_COUNTS = 50;
export const MAX_FEEDBACK = 20;
export const MAX_BODY_DEPTH = 32;
const CONFIG_TTL_MS = 60_000;
const RETRY_AFTER_SECONDS = 60;

export const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, content-encoding",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export interface ClientConfig {
  enabled: boolean;
  min_severity: string | null;
  drop_fingerprints: string[];
  heartbeat: boolean;
}

export const DEFAULT_CONFIG: ClientConfig = {
  enabled: true,
  min_severity: null,
  drop_fingerprints: [],
  heartbeat: true,
};

export interface HandlerDeps {
  rpc: Rpc;
  /** Keys a client may send: the anon key, plus publishable/old keys. */
  keys: string[];
  /**
   * HMAC key for the client-IP group (`ipGroup`). The service-role key in
   * production: secret, and nothing else needs to be configured.
   */
  ipSecret: string;
  now?: () => number;
  log?: (line: string) => void;
}

interface Rejection {
  id: string | null;
  reason: string;
  permanent: boolean;
  index?: number;
}

type Outcome = { accepted: true } | {
  accepted: false;
  reason: string;
  permanent: boolean;
};

export function createHandler(
  deps: HandlerDeps,
): (req: Request) => Promise<Response> {
  const now = deps.now ?? Date.now;
  const log = deps.log ?? ((line: string) => console.log(line));
  const keys = deps.keys.filter((k) => k.length > 0);
  let cached: { config: ClientConfig; at: number } | null = null;
  // Every argument that reaches Postgres goes through sanitizeTree (NUL and
  // lone surrogates can't be stored).
  const rpc: Rpc = (name, p) => deps.rpc(name, sanitizeTree(p));

  /**
   * The owner's client config, cached for a minute. `null` when it can't be
   * read and nothing is cached: the response then carries no `config`, so a
   * database hiccup can't override a kill switch on clients for 24 h.
   */
  async function config(): Promise<ClientConfig | null> {
    if (cached !== null && now() - cached.at < CONFIG_TTL_MS) {
      return cached.config;
    }
    const { data, error } = await rpc("crash_get_config", {});
    if (error !== null || !isObject(data)) return cached?.config ?? null;
    cached = { config: sanitizeConfig(data), at: now() };
    return cached.config;
  }

  return async (req: Request): Promise<Response> => {
    const started = now();
    // Every answer given before the body is read drains it first (bounded):
    // the gateway doesn't deliver a response to an unread request (gzip.ts).
    if (req.method === "OPTIONS") {
      await drainBody(req);
      return new Response("ok", { headers: cors });
    }
    if (req.method !== "POST") {
      await drainBody(req);
      return json({ error: "method_not_allowed" }, 405);
    }
    if (!hasValidKey(req, keys)) {
      await drainBody(req);
      return json({ error: "invalid_key" }, 401);
    }

    let body: unknown;
    try {
      const bytes = await readRequestBody(req);
      body = JSON.parse(
        new TextDecoder("utf-8", { fatal: false }).decode(bytes),
      );
    } catch (error) {
      if (error instanceof BodyError) {
        log(summary({ status: error.status, error: error.code }));
        return json({ error: error.code }, error.status);
      }
      log(summary({ status: 400, error: "invalid_json" }));
      return json({ error: "invalid_json" }, 400);
    }

    if (!isObject(body) || jsonDepthExceeds(body, MAX_BODY_DEPTH)) {
      return json({ error: "invalid_request" }, 400);
    }
    const events = body.events ?? [];
    const counts = body.counts ?? [];
    const feedback = body.feedback ?? [];
    const health = body.health ?? null;
    if (
      !Array.isArray(events) || !Array.isArray(counts) ||
      !Array.isArray(feedback) ||
      (health !== null && !isObject(health))
    ) {
      return json({ error: "invalid_request" }, 400);
    }
    if (
      events.length > MAX_EVENTS || counts.length > MAX_COUNTS ||
      feedback.length > MAX_FEEDBACK
    ) {
      log(
        summary({
          status: 413,
          error: "too_many_items",
          events: events.length,
        }),
      );
      return json({ error: "too_many_items" }, 413);
    }

    // The limiter fails open: the per-install and global caps inside the
    // ingest RPC are the real guard.
    const installId = requestInstallId(events, health);
    const ipKey = await ipGroup(clientIp(req), deps.ipSecret);
    const limited = await rpc("crash_rate_limit", {
      ip_key: ipKey,
      install_id: installId,
    });
    if (
      limited.error === null && isObject(limited.data) &&
      limited.data.limited === true
    ) {
      log(summary({ status: 429, error: "rate_limited", ...ipSource(req) }));
      return json({ error: "rate_limited" }, 429, {
        "Retry-After": String(RETRY_AFTER_SECONDS),
      });
    }

    const accepted: string[] = [];
    const rejected: Rejection[] = [];
    const reasons: Record<string, number> = {};
    const reject = (r: Rejection) => {
      rejected.push(r);
      reasons[r.reason] = (reasons[r.reason] ?? 0) + 1;
    };

    // Events first, so counts and feedback in the same request find them.
    const seen = new Map<string, Outcome>();
    for (let index = 0; index < events.length; index++) {
      const event = events[index];
      const rawId = isObject(event) && typeof event.event_id === "string"
        ? event.event_id.slice(0, 200)
        : null;
      const key = rawId?.toLowerCase();
      if (key !== undefined && seen.has(key)) {
        const earlier = seen.get(key)!;
        if (earlier.accepted) accepted.push(rawId!);
        else {reject({
            id: rawId,
            reason: earlier.reason,
            permanent: earlier.permanent,
          });}
        continue;
      }
      const outcome = await ingestEvent(event, ipKey);
      if (key !== undefined) seen.set(key, outcome);
      if (outcome.accepted) accepted.push(rawId!);
      else {
        reject({
          id: rawId,
          reason: outcome.reason,
          permanent: outcome.permanent,
          ...(rawId === null ? { index } : {}),
        });
      }
    }

    for (let index = 0; index < counts.length; index++) {
      const checked = validateCounts(counts[index]);
      if (checked.problem) {
        reject({
          id: checked.id,
          ...checked.problem,
          ...(checked.id === null ? { index } : {}),
        });
        continue;
      }
      const outcome = mapItem(
        await rpc("crash_add_occurrences", checked.args),
      );
      if (outcome.accepted) accepted.push(checked.id!);
      else {reject({
          id: checked.id,
          reason: outcome.reason,
          permanent: outcome.permanent,
        });}
    }

    for (let index = 0; index < feedback.length; index++) {
      const checked = validateFeedback(feedback[index]);
      if (checked.problem) {
        reject({
          id: checked.id,
          ...checked.problem,
          ...(checked.id === null ? { index } : {}),
        });
        continue;
      }
      const outcome = mapItem(
        await rpc("crash_ingest_feedback", {
          ...checked.args,
          install_id: installId,
        }),
      );
      if (outcome.accepted) accepted.push(checked.id!);
      else {reject({
          id: checked.id,
          reason: outcome.reason,
          permanent: outcome.permanent,
        });}
    }

    let healthResult: JsonObject | undefined;
    if (health !== null) {
      const checked = validateHealth(health, now());
      if (checked.problem) {
        healthResult = { status: "rejected", ...checked.problem };
      } else {
        const outcome = mapItem(
          await rpc("crash_ingest_health", checked.args),
        );
        healthResult = outcome.accepted ? { status: "accepted" } : {
          status: "rejected",
          reason: outcome.reason,
          permanent: outcome.permanent,
        };
      }
    }

    const response: JsonObject = {
      accepted,
      rejected: rejected as unknown as JsonObject[],
    };
    const known = await config();
    if (known !== null) response.config = known as unknown as JsonObject;
    if (healthResult !== undefined) response.health = healthResult;
    log(summary({
      status: 200,
      events: events.length,
      counts: counts.length,
      feedback: feedback.length,
      health: healthResult === undefined ? null : String(healthResult.status),
      accepted: accepted.length,
      rejected: reasons,
      config: known !== null,
      ...ipSource(req),
      ms: now() - started,
    }));
    return json(response, 200);
  };

  async function ingestEvent(event: unknown, ipKey: string): Promise<Outcome> {
    let size: number;
    try {
      size = utf8Length(JSON.stringify(event));
    } catch {
      return { accepted: false, reason: "not_an_object", permanent: true };
    }
    const problem = validateEnvelope(event, size);
    if (problem) return { accepted: false, ...problem };
    const { args } = normalizeEvent(event as JsonObject, now());
    return mapItem(await rpc("crash_ingest_event", { ...args, ip_key: ipKey }));
  }
}

/** Maps an item RPC result to accepted / rejected. */
export function mapItem(result: { data: unknown; error: unknown }): Outcome {
  if (result.error !== null || !isObject(result.data)) {
    return { accepted: false, reason: "server_error", permanent: false };
  }
  const data = result.data;
  switch (data.status) {
    case "accepted":
    case "duplicate":
      return { accepted: true };
    case "unknown_event":
      return { accepted: false, reason: "unknown_event", permanent: false };
    case "rejected":
      return {
        accepted: false,
        reason: typeof data.reason === "string" ? data.reason : "rejected",
        permanent: data.permanent === true,
      };
    default:
      return { accepted: false, reason: "server_error", permanent: false };
  }
}

export function sanitizeConfig(value: unknown): ClientConfig {
  if (!isObject(value)) return DEFAULT_CONFIG;
  const min = value.min_severity;
  return {
    enabled: value.enabled !== false,
    min_severity: typeof min === "string" ? min : null,
    drop_fingerprints: Array.isArray(value.drop_fingerprints)
      ? value.drop_fingerprints.filter((f): f is string =>
        typeof f === "string"
      ).slice(0, 200)
      : [],
    heartbeat: value.heartbeat !== false,
  };
}

function requestInstallId(events: unknown[], health: unknown): string | null {
  for (const event of events) {
    if (
      isObject(event) && isObject(event.app) && isUuid(event.app.install_id)
    ) {
      return (event.app.install_id as string).toLowerCase();
    }
  }
  if (isObject(health) && isUuid(health.install_id)) {
    return (health.install_id as string).toLowerCase();
  }
  return null;
}

/**
 * The client address for the per-IP limits: `cf-connecting-ip`, else the
 * first `x-forwarded-for` entry, else `x-real-ip` (as _shared/rate_limit.ts).
 * If the platform doesn't set the first one itself, the others can be chosen
 * by the client, so per-IP limits are a courtesy: the per-install and global
 * caps in the RPCs are the guard. `ipSource` logs which headers were present
 * (never their values) so the deployed platform can be checked.
 */
export function clientIp(req: Request): string {
  const cf = req.headers.get("cf-connecting-ip")?.trim();
  if (cf) return cf.slice(0, 64);
  const xff = req.headers.get("x-forwarded-for");
  if (xff) {
    const first = xff.split(",")[0].trim();
    if (first) return first.slice(0, 64);
  }
  return (req.headers.get("x-real-ip") ?? "unknown").slice(0, 64);
}

/**
 * The client's IP group: the first 3 hex digits (12 bits) of
 * HMAC-SHA256(secret, ip). The database only ever sees the group: it keys the
 * limiter buckets and the per-IP event budget, so their number is bounded
 * (4,096) and no IP can be recovered from them.
 */
export async function ipGroup(ip: string, secret: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret.length > 0 ? secret : "crash-ingest"),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = new Uint8Array(
    await crypto.subtle.sign(
      "HMAC",
      key,
      new TextEncoder().encode(`crash-ip|${ip}`),
    ),
  );
  return [...mac.subarray(0, 2)].map((b) => b.toString(16).padStart(2, "0"))
    .join("").slice(0, 3);
}

export function ipSource(req: Request): { ip_headers: string[] } {
  const present: string[] = [];
  if (req.headers.has("cf-connecting-ip")) present.push("cf-connecting-ip");
  const xff = req.headers.get("x-forwarded-for");
  if (xff !== null) present.push(`x-forwarded-for(${xff.split(",").length})`);
  if (req.headers.has("x-real-ip")) present.push("x-real-ip");
  return { ip_headers: present };
}

export function hasValidKey(req: Request, keys: string[]): boolean {
  const candidates: string[] = [];
  const apikey = req.headers.get("apikey");
  if (apikey) candidates.push(apikey.trim());
  const auth = req.headers.get("authorization");
  if (auth && /^bearer\s+/i.test(auth)) {
    candidates.push(auth.replace(/^bearer\s+/i, "").trim());
  }
  for (const candidate of candidates) {
    for (const key of keys) {
      if (constantTimeEqual(candidate, key)) return true;
    }
  }
  return false;
}

function constantTimeEqual(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let difference = 0;
  for (let i = 0; i < left.length; i++) {
    difference |= left.charCodeAt(i) ^ right.charCodeAt(i);
  }
  return difference === 0;
}

function summary(fields: Record<string, unknown>): string {
  // Counts and reasons only: never ids, payloads, messages or emails.
  return JSON.stringify({ fn: "crash-ingest", ...fields });
}

function json(
  body: unknown,
  status: number,
  extra: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, ...extra, "Content-Type": "application/json" },
  });
}
