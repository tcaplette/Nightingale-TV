const URL_ = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;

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

async function rpc(name: string, args: Record<string, unknown>): Promise<any> {
  const r = await fetch(`${URL_}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  if (!r.ok) throw new Error(`${name}: ${r.status} ${await r.text()}`);
  return await r.json();
}

const CODE_RE = /^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$/;

async function body(req: Request): Promise<Record<string, unknown>> {
  try { return await req.json(); } catch { return {}; }
}

// POST {} → {status: ok, household_kept}. Removes the share account.
// Without a household (Household sync) on the same account, the account itself
// goes: every share table cascades from auth.users, and every refresh token
// goes with it, so other devices find out on their next request.
// With a household (household-sync D16), the account stays for Household
// sync: Sharing's rows are deleted one by one, and each device's Sharing finds
// out on its next request that it has no share profile, and signs out there.
Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const user = await caller(req);
  if (!user) return json({ error: "unauthorized" }, 401);
  try {
    const households = await fetch(`${URL_}/rest/v1/hs_households?owner=eq.${user}&select=id`, {
      headers: { apikey: SERVICE, Authorization: `Bearer ${SERVICE}` },
    });
    // A backend without Household sync's tables answers 404: no household.
    const kept = households.ok && ((await households.json()) as unknown[]).length > 0;
    if (kept) {
      await rpc("share_delete_user_rows", { p_user: user });
      return json({ status: "ok", household_kept: true });
    }
    const r = await fetch(`${URL_}/auth/v1/admin/users/${user}`, {
      method: "DELETE",
      headers: { apikey: SERVICE, Authorization: `Bearer ${SERVICE}` },
    });
    if (!r.ok) {
      console.error("delete", r.status, await r.text());
      return json({ error: "server" }, 500);
    }
    return json({ status: "ok", household_kept: false });
  } catch (e) {
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
