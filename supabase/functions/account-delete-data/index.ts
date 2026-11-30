// Delete account data (account; 2026-11-29-household-sync D16). Removes every stored file of the
// caller's household, then the household (its records, deletion markers,
// devices and head cascade from it), then the account itself when it holds
// no Sharing data. Every device finds out on its next call (acct_device_removed)
// and signs out, keeping its setup. The devices are removed first and the head
// is touched, so each connected device is nudged over Realtime to make that
// call at once instead of at its next safety pull.
//
// POST, Authorization: Bearer <the signed-in user's token>
//   → {status: "ok", account_deleted: boolean}
const URL_ = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const BUCKET = "account-files";
const NUDGE_MS = 3000;
const ADMIN = { apikey: SERVICE, Authorization: `Bearer ${SERVICE}` };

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

async function rest(path: string, init: RequestInit = {}): Promise<any> {
  const r = await fetch(`${URL_}/rest/v1/${path}`, {
    ...init,
    headers: { ...ADMIN, "Content-Type": "application/json", ...(init.headers ?? {}) },
  });
  const text = await r.text();
  if (!r.ok) throw new Error(`${path}: ${r.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

// Every object under <household>/, in pages, deleted page by page.
async function deleteFiles(household: string): Promise<void> {
  for (;;) {
    const r = await fetch(`${URL_}/storage/v1/object/list/${BUCKET}`, {
      method: "POST",
      headers: { ...ADMIN, "Content-Type": "application/json" },
      body: JSON.stringify({ prefix: household, limit: 1000, offset: 0 }),
    });
    if (!r.ok) throw new Error(`list: ${r.status} ${await r.text()}`);
    const page: { name: string }[] = await r.json();
    if (page.length === 0) return;
    const d = await fetch(`${URL_}/storage/v1/object/${BUCKET}`, {
      method: "DELETE",
      headers: { ...ADMIN, "Content-Type": "application/json" },
      body: JSON.stringify({ prefixes: page.map((o) => `${household}/${o.name}`) }),
    });
    if (!d.ok) throw new Error(`delete: ${d.status} ${await d.text()}`);
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const user = await caller(req);
  if (!user) return json({ error: "unauthorized" }, 401);
  try {
    const rows: { id: string }[] = await rest(`acct_households?owner=eq.${user}&select=id`);
    for (const { id } of rows) {
      await rest(`acct_devices?household_id=eq.${id}`, { method: "DELETE" });
      await rest(`acct_heads?household_id=eq.${id}`, {
        method: "PATCH",
        body: JSON.stringify({ at: new Date().toISOString() }),
      });
      // Realtime checks the head's RLS (the household's owner) when it
      // delivers the nudge, so the household stays a moment longer.
      await new Promise((done) => setTimeout(done, NUDGE_MS));
      await deleteFiles(id);
      await rest(`acct_households?id=eq.${id}`, { method: "DELETE" });
    }
    // The account goes too, unless Sharing still uses it.
    const share: unknown[] = await rest(`share_profiles?user_id=eq.${user}&select=user_id`);
    let accountDeleted = false;
    if (share.length === 0) {
      const r = await fetch(`${URL_}/auth/v1/admin/users/${user}`, { method: "DELETE", headers: ADMIN });
      if (!r.ok) throw new Error(`delete user: ${r.status} ${await r.text()}`);
      accountDeleted = true;
    }
    return json({ status: "ok", account_deleted: accountDeleted });
  } catch (e) {
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
