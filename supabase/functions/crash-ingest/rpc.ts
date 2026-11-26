// A minimal PostgREST RPC client for the service-role wrappers
// (`public.crash_*`, each taking and returning one jsonb `p`). It sends the
// same `apikey` + `Authorization: Bearer` pair supabase-js sends, without
// pulling supabase-js into this function, so `deno check` and the tests run
// offline and the fetch can be faked in tests.

export interface RpcError {
  status: number;
  code: string | null;
}

export type RpcResult = { data: unknown; error: null } | {
  data: null;
  error: RpcError;
};

export type Rpc = (name: string, p: unknown) => Promise<RpcResult>;

export function createRpc(
  url: string,
  serviceKey: string,
  fetchImpl: typeof fetch = fetch,
  timeoutMs = 8000,
): Rpc {
  const base = url.replace(/\/+$/, "");
  return async (name, p) => {
    try {
      const response = await fetchImpl(`${base}/rest/v1/rpc/${name}`, {
        method: "POST",
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
          "Content-Type": "application/json",
          Accept: "application/json",
        },
        body: JSON.stringify({ p }),
        signal: AbortSignal.timeout(timeoutMs),
      });
      const text = await response.text();
      if (!response.ok) {
        // Only the status and SQLSTATE are kept: a PostgREST message can
        // quote input values, and nothing from a payload may reach the logs.
        let code: string | null = null;
        try {
          const body = JSON.parse(text);
          if (body && typeof body.code === "string") {
            code = body.code.slice(0, 16);
          }
        } catch {
          // not JSON
        }
        return { data: null, error: { status: response.status, code } };
      }
      return { data: text.length === 0 ? null : JSON.parse(text), error: null };
    } catch (error) {
      const code = error instanceof Error
        ? error.name.slice(0, 32)
        : "fetch_failed";
      return { data: null, error: { status: 0, code } };
    }
  };
}
