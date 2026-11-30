// account (2026-11-29-household-sync D12): the nightly clean-up of stored files, called by the
// database (pg_cron through pg_net, 20261201000012) with the shared secret.
// Removes the objects of files no live file record names any more (older
// than a day, which includes uploads that never finished), then has the
// database forget them and put the counters right.
//
// POST, header x-acct-cron: ACCT_CRON_SECRET → {removed: n}
const URL_ = Deno.env.get("SUPABASE_URL")!;
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SECRET = Deno.env.get("ACCT_CRON_SECRET") ?? "";
const BUCKET = "account-files";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

// Compares without leaking how much matched through timing.
function same(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

async function rpc(name: string, args: Record<string, unknown>): Promise<any> {
  const r = await fetch(`${URL_}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  const text = await r.text();
  if (!r.ok) throw new Error(`${name}: ${r.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  if (SECRET.length < 32 || !same(req.headers.get("x-acct-cron") ?? "", SECRET)) {
    return json({ error: "unauthorized" }, 401);
  }
  try {
    const gone: { household_id: string; sha256: string }[] = await rpc("acct_gc_candidates", {});
    const removed: typeof gone = [];
    // Storage deletes up to 1000 objects a request; an object already missing
    // is simply not in the answer, and is forgotten all the same.
    for (let i = 0; i < gone.length; i += 1000) {
      const batch = gone.slice(i, i + 1000);
      const r = await fetch(`${URL_}/storage/v1/object/${BUCKET}`, {
        method: "DELETE",
        headers: { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json" },
        body: JSON.stringify({ prefixes: batch.map((f) => `${f.household_id}/${f.sha256}`) }),
      });
      if (!r.ok) {
        console.error("delete", r.status, await r.text());
        continue;
      }
      removed.push(...batch);
    }
    await rpc("acct_gc_done", { p_removed: removed });
    return json({ removed: removed.length });
  } catch (e) {
    console.error(e);
    return json({ error: "server" }, 500);
  }
});
