// crash-ingest: the endpoint the app's diagnostics sender posts to (plan
// section 5, Phase 3). `verify_jwt = false` in supabase/config.toml: the key
// is checked here instead, so a key rotation or the move to publishable keys
// can't lock shipped clients out of crash reporting.
//
// Secrets:
//   SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, SUPABASE_ANON_KEY: provided by
//     the platform.
//   CRASH_INGEST_CLIENT_KEYS (optional): comma-separated extra keys clients
//     may send (a publishable key, or the old anon key after a rotation).
//
// Logs carry counts and rejection reasons only, never request bodies.

import { createHandler } from "./handler.ts";
import { createRpc } from "./rpc.ts";

const extra = (Deno.env.get("CRASH_INGEST_CLIENT_KEYS") ?? "")
  .split(",")
  .map((key) => key.trim())
  .filter((key) => key.length > 0);

const handler = createHandler({
  rpc: createRpc(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  ),
  keys: [Deno.env.get("SUPABASE_ANON_KEY") ?? "", ...extra],
  ipSecret: Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
});

Deno.serve(async (req) => {
  try {
    return await handler(req);
  } catch (error) {
    console.error(
      "crash-ingest failed",
      error instanceof Error ? error.name : "unknown",
    );
    return new Response(JSON.stringify({ error: "internal_error" }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
