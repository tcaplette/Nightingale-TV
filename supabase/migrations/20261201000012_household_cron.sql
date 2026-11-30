-- household-sync: scheduled clean-up (sync-backend, design D12, D13).
--   hs-purge  daily 03:17 UTC: deletion markers older than 90 days
--   hs-gc     daily 03:47 UTC: household-gc removes unreferenced files
-- household-gc is called through pg_net with the project's address and a
-- secret that only the function and the database know. Both are kept in
-- Vault by `supabase/deploy.sh secrets` (hs_project_url, hs_cron_secret);
-- until they are there, the call does nothing.

create extension if not exists pg_cron;
create extension if not exists pg_net;

create function public.hs_call_gc() returns void
language plpgsql security definer set search_path = public as $$
declare
  url text;
  secret text;
begin
  select decrypted_secret into url from vault.decrypted_secrets where name = 'hs_project_url';
  select decrypted_secret into secret from vault.decrypted_secrets where name = 'hs_cron_secret';
  if url is null or secret is null then return; end if;
  perform net.http_post(
    url := url || '/functions/v1/household-gc',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-hs-cron', secret),
    body := '{}'::jsonb,
    timeout_milliseconds := 60000);
end $$;
revoke execute on function public.hs_call_gc() from public, anon, authenticated;

do $do$
begin
  perform cron.schedule('hs-purge', '17 3 * * *', $$select public.hs_purge()$$);
  perform cron.schedule('hs-gc', '47 3 * * *', $$select public.hs_call_gc()$$);
end $do$;
