// account (2026-11-29-household-sync D12): stores one of a household's files (a custom logo or a
// picked Live TV file), content-addressed at account-files/<household>/<sha256>.
//
// POST, Authorization: Bearer <the signed-in user's token>, body: the file's
// bytes, header x-sha256: their sha256 in hex.
//   → 200 {status: "stored" | "exists"}
//   → 413 {error: "acct_limit:files"}  over 5 MB, or the household's files are full
//   → 400 {error: "acct_bad_request"}  the bytes don't match x-sha256
//   → 404 {error: "acct_device_removed"}  the account has no household
// The function reads the bytes itself, so the size and the hash are checked,
// not taken on trust, before anything is counted or stored.
const URL_ = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const MAX = 5 * 1024 * 1024;
const BUCKET = "account-files";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

// The caller's account, checked with Auth itself (works with any JWT signing key).
async function caller(req: Request): Promise<string | null> {
  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ")) return null;
  const r = await fetch(`${URL_}/auth/v1/user`, { headers: { Authorization: auth, apikey: ANON } });
  if (!r.ok) return null;
  const u = await r.json();
  return typeof u?.id === "string" ? u.id : null;
}

// An acct_* error raised by the database, or null.
function acctError(text: string): string | null {
  const m = text.match(/acct_(limit:[a-z]+|device_removed|bad_request)/);
  return m ? `acct_${m[1]}` : null;
}

async function rpc(name: string, args: Record<string, unknown>): Promise<any> {
  const r = await fetch(`${URL_}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  const text = await r.text();
  if (!r.ok) {
    const e = new Error(`${name}: ${r.status} ${text}`);
    (e as any).acct = acctError(text);
    throw e;
  }
  return text ? JSON.parse(text) : null;
}

function status(acct: string): number {
  if (acct.startsWith("acct_limit")) return 413;
  if (acct === "acct_device_removed") return 404;
  return 400;
}

// Reads the body, keeping at most MAX bytes; null when it is bigger. A body
// over MAX is read on to its end (up to DRAIN) before the answer: Supabase's
// platform doesn't deliver an answer to a request whose body was left unread
// (it times out, or answers 503), so the client would never hear "too big".
const DRAIN = 16 * 1024 * 1024;
async function readCapped(req: Request): Promise<Uint8Array<ArrayBuffer> | null> {
  const reader = req.body?.getReader();
  if (!reader) return new Uint8Array(new ArrayBuffer(0));
  const parts: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.length;
    if (size > DRAIN) {
      await reader.cancel();
      return null;
    }
    if (size <= MAX) parts.push(value);
  }
  if (size > MAX) return null;
  const out = new Uint8Array(new ArrayBuffer(size));
  let at = 0;
  for (const p of parts) {
    out.set(p, at);
    at += p.length;
  }
  return out;
}

async function sha256Hex(bytes: Uint8Array<ArrayBuffer>): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
  return Array.from(d, (b) => b.toString(16).padStart(2, "0")).join("");
}

// An answer before the body was needed: the body is read through first, for
// the reason readCapped gives.
async function early(req: Request, body: unknown, status: number): Promise<Response> {
  await readCapped(req).catch(() => null);
  return json(body, status);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return early(req, { error: "method" }, 405);
  const user = await caller(req);
  if (!user) return early(req, { error: "unauthorized" }, 401);
  const claimed = (req.headers.get("x-sha256") ?? "").toLowerCase();
  if (!/^[0-9a-f]{64}$/.test(claimed)) return early(req, { error: "acct_bad_request" }, 400);
  if (Number(req.headers.get("Content-Length") ?? "0") > DRAIN) return json({ error: "acct_limit:files" }, 413);
  const bytes = await readCapped(req);
  if (bytes === null) return json({ error: "acct_limit:files" }, 413);
  if (bytes.length === 0 || (await sha256Hex(bytes)) !== claimed) return json({ error: "acct_bad_request" }, 400);
  try {
    const grant = await rpc("acct_grant_upload", { p_user: user, p_sha256: claimed, p_size: bytes.length });
    if (grant.status === "exists" && grant.stored) return json({ status: "exists" });
    const r = await fetch(`${URL_}/storage/v1/object/${BUCKET}/${grant.household_id}/${claimed}`, {
      method: "POST",
      headers: {
        apikey: SERVICE,
        Authorization: `Bearer ${SERVICE}`,
        "Content-Type": "application/octet-stream",
        "x-upsert": "true",
      },
      body: bytes,
    });
    if (!r.ok) {
      console.error("store", r.status, await r.text());
      return json({ error: "server" }, 500);
    }
    await rpc("acct_file_stored", { p_household: grant.household_id, p_sha256: claimed });
    return json({ status: "stored" });
  } catch (e) {
    const acct = (e as any).acct as string | null;
    if (acct) return json({ error: acct }, status(acct));
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
