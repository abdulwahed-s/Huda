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
        let code: string | null = null;
        try {
          const body = JSON.parse(text);
          if (body && typeof body.code === "string") {
            code = body.code.slice(0, 16);
          }
        } catch {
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
