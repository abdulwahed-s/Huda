// Makes any JSON value storable in Postgres: U+0000 and lone UTF-16
// surrogates become U+FFFD in every string value and every key. Postgres text
// and jsonb reject both (`unsupported Unicode escape sequence`), and an event
// that can never be stored would be retried by the device for 30 days.
//
// Deliberately separate from scrubText: it is not a privacy rule, so the
// shared scrub vectors and the Dart scrubber stay as they are. It runs on the
// final RPC arguments, after scrubbing and capping (capText can split a
// surrogate pair).

// A NUL, a high surrogate not followed by a low one, or a low surrogate not
// preceded by a high one.
// (no-control-regex: matching NUL is the point.)
const unstorable =
  // deno-lint-ignore no-control-regex
  /\u0000|[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/g;
// deno-lint-ignore no-control-regex
const probe = /\u0000|[\uD800-\uDFFF]/;

export function sanitizeText(text: string): string {
  return probe.test(text) ? text.replace(unstorable, "�") : text;
}

/** A copy of `value` with every string and key sanitized. */
export function sanitizeTree(value: unknown): unknown {
  if (typeof value === "string") return sanitizeText(value);
  if (Array.isArray(value)) return value.map(sanitizeTree);
  if (value !== null && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (
      const [key, item] of Object.entries(value as Record<string, unknown>)
    ) {
      out[sanitizeText(key)] = sanitizeTree(item);
    }
    return out;
  }
  return value;
}
