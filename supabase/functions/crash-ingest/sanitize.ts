const unstorable =
  // deno-lint-ignore no-control-regex
  /\u0000|[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/g;
// deno-lint-ignore no-control-regex
const probe = /\u0000|[\uD800-\uDFFF]/;

export function sanitizeText(text: string): string {
  return probe.test(text) ? text.replace(unstorable, "�") : text;
}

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
