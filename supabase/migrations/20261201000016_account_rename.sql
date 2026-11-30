-- account (account-backend, design D9): Household sync is now Account, all the way
-- down. Every hs_* table, index, constraint, sequence, policy and function becomes
-- acct_*, the clean-up jobs become acct-purge and acct-gc, and the files move to the
-- account-files bucket. Every household, record, device, deletion marker and stored
-- file is kept: tables are renamed in place, and `supabase/deploy.sh files` moves the
-- stored objects (Storage keeps their bytes outside the database) and then deletes
-- the empty household-files bucket.
--
-- Errors are raised as their message text, as before, under the new names:
--   acct_device_removed, acct_limit:records, acct_limit:files, acct_limit:devices,
--   acct_bad_request.
-- acct_schema_version() answers 2. A backend that has only hs_schema_version() is
-- one this migration hasn't reached: the app says it needs updating.
-- Undone by supabase/rollback/20261201000016_account_rename_down.sql.

-- 1. The clean-up schedule stops (it is made again under the new names at the end).
select cron.unschedule(jobname) from cron.job where jobname in ('hs-purge', 'hs-gc');

-- 2. The policies, which call hs_my_household(), and the functions go; plpgsql bodies
-- keep the names they were written with, so every function is made again below.
drop policy if exists hs_files_read on storage.objects;
drop policy if exists hs_households_select on public.hs_households;
drop policy if exists hs_devices_select on public.hs_devices;
drop policy if exists hs_records_select on public.hs_records;
drop policy if exists hs_heads_select on public.hs_heads;
drop policy if exists hs_files_select on public.hs_files;
drop function if exists public.hs_schema_version();
drop function if exists public.hs_now();
drop function if exists public.hs_household_for(uuid);
drop function if exists public.hs_register_device(uuid,text,text,text);
drop function if exists public.hs_apply(uuid,uuid,text,text,jsonb,timestamp with time zone);
drop function if exists public.hs_finish(uuid);
drop function if exists public.hs_push(uuid,jsonb);
drop function if exists public.hs_replace(uuid,jsonb,timestamp with time zone);
drop function if exists public.hs_pull(uuid,bigint,integer);
drop function if exists public.hs_touch(uuid,text);
drop function if exists public.hs_devices_list(uuid);
drop function if exists public.hs_remove_device(uuid,uuid);
drop function if exists public.hs_purge();
drop function if exists public.hs_grant_upload(uuid,text,integer);
drop function if exists public.hs_file_stored(uuid,text);
drop function if exists public.hs_gc_candidates();
drop function if exists public.hs_gc_done(jsonb);
drop function if exists public.hs_my_household();
drop function if exists public.hs_call_gc();

-- 3. Tables, their indexes and constraints, and the sequence, renamed: every row stays.
alter table public.hs_households rename to acct_households;
alter table public.hs_devices rename to acct_devices;
alter table public.hs_records rename to acct_records;
alter table public.hs_heads rename to acct_heads;
alter table public.hs_files rename to acct_files;
alter index public.hs_devices_pkey rename to acct_devices_pkey;
alter index public.hs_files_pkey rename to acct_files_pkey;
alter index public.hs_heads_pkey rename to acct_heads_pkey;
alter index public.hs_households_owner_key rename to acct_households_owner_key;
alter index public.hs_households_pkey rename to acct_households_pkey;
alter index public.hs_records_markers_idx rename to acct_records_markers_idx;
alter index public.hs_records_pkey rename to acct_records_pkey;
alter index public.hs_records_seq_idx rename to acct_records_seq_idx;
alter table public.acct_devices rename constraint hs_devices_app_version_check to acct_devices_app_version_check;
alter table public.acct_devices rename constraint hs_devices_household_id_fkey to acct_devices_household_id_fkey;
alter table public.acct_devices rename constraint hs_devices_kind_check to acct_devices_kind_check;
alter table public.acct_devices rename constraint hs_devices_name_check to acct_devices_name_check;
alter table public.acct_files rename constraint hs_files_household_id_fkey to acct_files_household_id_fkey;
alter table public.acct_files rename constraint hs_files_sha256_check to acct_files_sha256_check;
alter table public.acct_files rename constraint hs_files_size_check to acct_files_size_check;
alter table public.acct_heads rename constraint hs_heads_household_id_fkey to acct_heads_household_id_fkey;
alter table public.acct_households rename constraint hs_households_owner_fkey to acct_households_owner_fkey;
alter table public.acct_records rename constraint hs_records_household_id_fkey to acct_records_household_id_fkey;
alter table public.acct_records rename constraint hs_records_key_check to acct_records_key_check;
alter table public.acct_records rename constraint hs_records_kind_check to acct_records_kind_check;
alter sequence public.hs_seq rename to acct_seq;

-- 4. The functions, with the bodies of hs_* and the new names (schema version 2).
CREATE OR REPLACE FUNCTION public.acct_schema_version()
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select 2 $function$;

CREATE OR REPLACE FUNCTION public.acct_now()
 RETURNS timestamp with time zone
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select now() $function$;

CREATE OR REPLACE FUNCTION public.acct_household_for(p_device uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid;
begin
  select id into h from public.acct_households where owner = (select auth.uid());
  if h is null or not exists (select 1 from public.acct_devices where household_id = h and id = p_device) then
    raise exception 'acct_device_removed' using errcode = 'P0001';
  end if;
  return h;
end $function$;

CREATE OR REPLACE FUNCTION public.acct_register_device(p_device uuid, p_name text, p_kind text, p_app_version text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  me uuid := (select auth.uid());
  h uuid;
  made boolean := false;
  n integer;
begin
  if me is null then raise exception 'acct_bad_request' using errcode = 'P0001'; end if;
  select id into h from public.acct_households where owner = me;
  if h is null then
    insert into public.acct_households (owner) values (me)
      on conflict (owner) do nothing
      returning id into h;
    if h is null then
      select id into h from public.acct_households where owner = me;
    else
      made := true;
      insert into public.acct_heads (household_id) values (h);
    end if;
  end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  if not exists (select 1 from public.acct_devices where household_id = h and id = p_device) then
    select count(*) into n from public.acct_devices where household_id = h;
    if n >= 10 then raise exception 'acct_limit:devices' using errcode = 'P0001'; end if;
  end if;
  insert into public.acct_devices (household_id, id, name, kind, app_version, last_seen)
    values (h, p_device, left(coalesce(nullif(btrim(p_name), ''), 'Device'), 60), p_kind,
            left(coalesce(p_app_version, ''), 40), now())
    on conflict (household_id, id) do update
      set name = excluded.name, kind = excluded.kind, app_version = excluded.app_version, last_seen = now();
  return jsonb_build_object(
    'household_id', h,
    'created', made,
    'head', (select seq from public.acct_heads where household_id = h),
    'purged_seq', (select purged_seq from public.acct_households where id = h),
    'live_count', (select count(*) from public.acct_records where household_id = h and data is not null));
end $function$;

CREATE OR REPLACE FUNCTION public.acct_apply(h uuid, p_device uuid, p_kind text, p_key text, p_data jsonb, p_at timestamp with time zone)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  d jsonb := case when p_data is null or jsonb_typeof(p_data) = 'null' then null else p_data end;
  sz integer := coalesce(pg_column_size(d), 0);
  old record;
  s bigint;
begin
  if p_kind is null or p_kind !~ '^[a-z_]{1,30}$' or p_key is null or char_length(p_key) not between 1 and 300 then
    raise exception 'acct_bad_request' using errcode = 'P0001';
  end if;
  if sz > 1048576 then raise exception 'acct_limit:records' using errcode = 'P0001'; end if;
  select changed_at, changed_by, size into old
    from public.acct_records where household_id = h and kind = p_kind and key = p_key;
  -- Newest by the backend's clock wins; ties go to the higher device id, so
  -- every device agrees (D6). The same device at the same time is its own
  -- later change, which applies.
  if found and (old.changed_at, old.changed_by) > (p_at, p_device) then
    return null;
  end if;
  s := nextval('public.acct_seq');
  insert into public.acct_records (household_id, kind, key, data, changed_at, changed_by, seq, size)
    values (h, p_kind, p_key, d, p_at, p_device, s, sz)
    on conflict (household_id, kind, key) do update
      set data = excluded.data, changed_at = excluded.changed_at, changed_by = excluded.changed_by,
          seq = excluded.seq, size = excluded.size;
  update public.acct_households
     set record_bytes = record_bytes + sz - coalesce(old.size, 0),
         record_count = record_count + case when old.changed_at is null then 1 else 0 end
   where id = h;
  return s;
end $function$;

CREATE OR REPLACE FUNCTION public.acct_finish(h uuid)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  hh record;
  head bigint;
begin
  select record_bytes, record_count into hh from public.acct_households where id = h;
  if hh.record_bytes > 20971520 or hh.record_count > 50000 then
    raise exception 'acct_limit:records' using errcode = 'P0001';
  end if;
  select coalesce(max(seq), 0) into head from public.acct_records where household_id = h;
  update public.acct_heads set seq = head, at = now() where household_id = h and seq <> head;
  return head;
end $function$;

CREATE OR REPLACE FUNCTION public.acct_push(p_device uuid, p_changes jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid := public.acct_household_for(p_device);
  c jsonb;
  at_ timestamptz;
  s bigint;
  applied jsonb := '[]'::jsonb;
  ignored jsonb := '[]'::jsonb;
begin
  if jsonb_typeof(p_changes) is distinct from 'array' or jsonb_array_length(p_changes) > 500 then
    raise exception 'acct_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  for c in select value from jsonb_array_elements(p_changes) loop
    begin
      at_ := least(coalesce((c->>'made_at')::timestamptz, now()), now() + interval '60 seconds');
    exception when others then
      raise exception 'acct_bad_request' using errcode = 'P0001';
    end;
    s := public.acct_apply(h, p_device, c->>'kind', c->>'key', c->'data', at_);
    if s is null then
      ignored := ignored || jsonb_build_object('kind', c->>'kind', 'key', c->>'key');
    else
      applied := applied || jsonb_build_object('kind', c->>'kind', 'key', c->>'key', 'seq', s);
    end if;
  end loop;
  return jsonb_build_object('applied', applied, 'ignored', ignored, 'head', public.acct_finish(h));
end $function$;

CREATE OR REPLACE FUNCTION public.acct_replace(p_device uuid, p_keep jsonb, p_at timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid := public.acct_household_for(p_device);
  at_ timestamptz := least(coalesce(p_at, now()), now() + interval '60 seconds');
  r record;
  n integer := 0;
begin
  if jsonb_typeof(p_keep) is distinct from 'array' then
    raise exception 'acct_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  for r in
    select rec.kind, rec.key from public.acct_records rec
     where rec.household_id = h and rec.data is not null
       and not exists (select 1 from jsonb_array_elements(p_keep) k
                        where k->>0 = rec.kind and k->>1 = rec.key)
  loop
    if public.acct_apply(h, p_device, r.kind, r.key, null, at_) is not null then
      n := n + 1;
    end if;
  end loop;
  return jsonb_build_object('deleted', n, 'head', public.acct_finish(h));
end $function$;

CREATE OR REPLACE FUNCTION public.acct_pull(p_device uuid, p_since bigint, p_limit integer DEFAULT 1000)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid := public.acct_household_for(p_device);
  lim integer := least(greatest(coalesce(p_limit, 1000), 1), 1000);
  since bigint := greatest(coalesce(p_since, 0), 0);
  head bigint;
  purged bigint;
  rows_ jsonb;
  taken integer;
  left_ boolean;
begin
  select seq into head from public.acct_heads where household_id = h;
  select purged_seq into purged from public.acct_households where id = h;
  if since > 0 and since < purged then
    return jsonb_build_object('rows', '[]'::jsonb, 'more', false, 'head', head, 'reset', true);
  end if;
  with page as (
    select r.kind, r.key, r.data, r.changed_at, r.changed_by, r.created_at, r.seq,
           sum(r.size) over (order by r.seq) - r.size as before
      from public.acct_records r
     where r.household_id = h and r.seq > since and (since > 0 or r.data is not null)
     order by r.seq
     limit lim + 1
  ), kept as (
    -- The first row always, then rows while the page is under 4 MB.
    select * from page where before < 4194304 or seq = (select min(seq) from page)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'kind', kind, 'key', key, 'data', data, 'changed_at', changed_at,
           'changed_by', changed_by, 'created_at', created_at, 'seq', seq) order by seq)
           filter (where rn <= lim), '[]'::jsonb),
         count(*) filter (where rn <= lim),
         count(*) > lim or (select count(*) from page) > count(*)
    into rows_, taken, left_
    from (select *, row_number() over (order by seq) as rn from kept) k;
  return jsonb_build_object('rows', rows_, 'more', left_, 'head', head, 'reset', false);
end $function$;

CREATE OR REPLACE FUNCTION public.acct_touch(p_device uuid, p_app_version text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid := public.acct_household_for(p_device);
begin
  update public.acct_devices
     set last_seen = now(), app_version = coalesce(left(p_app_version, 40), app_version)
   where household_id = h and id = p_device;
end $function$;

CREATE OR REPLACE FUNCTION public.acct_devices_list(p_device uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid := public.acct_household_for(p_device);
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
           'id', id, 'name', name, 'kind', kind, 'app_version', app_version, 'last_seen', last_seen)
           order by last_seen desc)
      from public.acct_devices where household_id = h), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.acct_remove_device(p_device uuid, p_target uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid := public.acct_household_for(p_device);
begin
  delete from public.acct_devices where household_id = h and id = p_target;
end $function$;

CREATE OR REPLACE FUNCTION public.acct_purge()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  n integer;
begin
  with gone as (
    delete from public.acct_records
     where data is null and changed_at < now() - interval '90 days'
    returning household_id, seq
  ), per as (
    select household_id, max(seq) as top, count(*) as cnt from gone group by household_id
  )
  update public.acct_households hh
     set purged_seq = greatest(hh.purged_seq, per.top),
         record_count = hh.record_count - per.cnt
    from per where hh.id = per.household_id;
  get diagnostics n = row_count;
  return n;
end $function$;

CREATE OR REPLACE FUNCTION public.acct_grant_upload(p_user uuid, p_sha256 text, p_size integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  h uuid;
  hh record;
begin
  select id into h from public.acct_households where owner = p_user;
  if h is null then raise exception 'acct_device_removed' using errcode = 'P0001'; end if;
  if p_sha256 is null or p_sha256 !~ '^[0-9a-f]{64}$' or p_size is null or p_size < 1 then
    raise exception 'acct_bad_request' using errcode = 'P0001';
  end if;
  if p_size > 5242880 then raise exception 'acct_limit:files' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  if exists (select 1 from public.acct_files where household_id = h and sha256 = p_sha256) then
    return jsonb_build_object('household_id', h, 'status', 'exists',
      'stored', (select stored from public.acct_files where household_id = h and sha256 = p_sha256));
  end if;
  select file_bytes, file_count into hh from public.acct_households where id = h;
  if hh.file_count + 1 > 300 or hh.file_bytes + p_size > 52428800 then
    raise exception 'acct_limit:files' using errcode = 'P0001';
  end if;
  insert into public.acct_files (household_id, sha256, size) values (h, p_sha256, p_size);
  update public.acct_households set file_bytes = file_bytes + p_size, file_count = file_count + 1 where id = h;
  return jsonb_build_object('household_id', h, 'status', 'granted', 'stored', false);
end $function$;

CREATE OR REPLACE FUNCTION public.acct_file_stored(p_household uuid, p_sha256 text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  update public.acct_files set stored = true where household_id = p_household and sha256 = p_sha256
$function$;

CREATE OR REPLACE FUNCTION public.acct_gc_candidates()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(jsonb_agg(x), '[]'::jsonb) from (
    -- Files no live file record names, older than a day (so a file uploaded
    -- just before its record is kept), which includes uploads that never
    -- finished.
    select jsonb_build_object('household_id', f.household_id::text, 'sha256', f.sha256) as x
      from public.acct_files f
     where f.created_at < now() - interval '1 day'
       and not exists (select 1 from public.acct_records r
                        where r.household_id = f.household_id and r.kind = 'file' and r.data is not null
                          and r.data->>'sha256' = f.sha256)
    union all
    -- Objects with no acct_files row: their household is gone.
    select jsonb_build_object('household_id', split_part(o.name, '/', 1), 'sha256', split_part(o.name, '/', 2))
      from storage.objects o
     where o.bucket_id = 'account-files' and o.created_at < now() - interval '1 day'
       and not exists (select 1 from public.acct_files f
                        where f.household_id::text = split_part(o.name, '/', 1)
                          and f.sha256 = split_part(o.name, '/', 2))
  ) t
$function$;

CREATE OR REPLACE FUNCTION public.acct_gc_done(p_removed jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  delete from public.acct_files f
   using jsonb_array_elements(coalesce(p_removed, '[]'::jsonb)) x
   where f.household_id::text = x->>'household_id' and f.sha256 = x->>'sha256';
  -- The counters, from the rows that are left.
  update public.acct_households hh
     set file_bytes = coalesce(t.bytes, 0), file_count = coalesce(t.n, 0)
    from (select h2.id, sum(f.size) as bytes, count(f.sha256) as n
            from public.acct_households h2 left join public.acct_files f on f.household_id = h2.id
           group by h2.id) t
   where hh.id = t.id and (hh.file_bytes, hh.file_count) is distinct from (coalesce(t.bytes, 0), coalesce(t.n, 0));
end $function$;

CREATE OR REPLACE FUNCTION public.acct_my_household()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select id from public.acct_households where owner = (select auth.uid())
$function$;

CREATE OR REPLACE FUNCTION public.acct_call_gc()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  url text;
  secret text;
begin
  select decrypted_secret into url from vault.decrypted_secrets where name = 'acct_project_url';
  select decrypted_secret into secret from vault.decrypted_secrets where name = 'acct_cron_secret';
  if url is null or secret is null then return; end if;
  perform net.http_post(
    url := url || '/functions/v1/account-gc',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-acct-cron', secret),
    body := '{}'::jsonb,
    timeout_milliseconds := 60000);
end $function$;

CREATE OR REPLACE FUNCTION public.share_delete_user_rows(p_user uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  fk record;
  n integer;
  total integer := 0;
begin
  for fk in
    select c.conrelid::regclass as tbl, a.attname as col, c.confdeltype as action
      from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
      join pg_class t on t.oid = c.conrelid
      join pg_namespace ns on ns.oid = t.relnamespace
     where c.contype = 'f' and c.confrelid = 'auth.users'::regclass
       and array_length(c.conkey, 1) = 1
       and ns.nspname = 'public' and t.relname !~ '^acct_'
  loop
    if fk.action = 'n' then
      execute format('update %s set %I = null where %I = $1', fk.tbl, fk.col, fk.col) using p_user;
    else
      execute format('delete from %s where %I = $1', fk.tbl, fk.col) using p_user;
    end if;
    get diagnostics n = row_count;
    total := total + n;
  end loop;
  return total;
end $function$;

-- Who may call each one: as before.
revoke execute on function public.acct_schema_version() from public, anon, authenticated;
grant execute on function public.acct_schema_version() to anon, authenticated, service_role;
revoke execute on function public.acct_now() from public, anon, authenticated;
grant execute on function public.acct_now() to authenticated, service_role;
revoke execute on function public.acct_household_for(uuid) from public, anon, authenticated;
grant execute on function public.acct_household_for(uuid) to service_role;
revoke execute on function public.acct_register_device(uuid,text,text,text) from public, anon, authenticated;
grant execute on function public.acct_register_device(uuid,text,text,text) to authenticated, service_role;
revoke execute on function public.acct_apply(uuid,uuid,text,text,jsonb,timestamp with time zone) from public, anon, authenticated;
grant execute on function public.acct_apply(uuid,uuid,text,text,jsonb,timestamp with time zone) to service_role;
revoke execute on function public.acct_finish(uuid) from public, anon, authenticated;
grant execute on function public.acct_finish(uuid) to service_role;
revoke execute on function public.acct_push(uuid,jsonb) from public, anon, authenticated;
grant execute on function public.acct_push(uuid,jsonb) to authenticated, service_role;
revoke execute on function public.acct_replace(uuid,jsonb,timestamp with time zone) from public, anon, authenticated;
grant execute on function public.acct_replace(uuid,jsonb,timestamp with time zone) to authenticated, service_role;
revoke execute on function public.acct_pull(uuid,bigint,integer) from public, anon, authenticated;
grant execute on function public.acct_pull(uuid,bigint,integer) to authenticated, service_role;
revoke execute on function public.acct_touch(uuid,text) from public, anon, authenticated;
grant execute on function public.acct_touch(uuid,text) to authenticated, service_role;
revoke execute on function public.acct_devices_list(uuid) from public, anon, authenticated;
grant execute on function public.acct_devices_list(uuid) to authenticated, service_role;
revoke execute on function public.acct_remove_device(uuid,uuid) from public, anon, authenticated;
grant execute on function public.acct_remove_device(uuid,uuid) to authenticated, service_role;
revoke execute on function public.acct_purge() from public, anon, authenticated;
grant execute on function public.acct_purge() to service_role;
revoke execute on function public.acct_grant_upload(uuid,text,integer) from public, anon, authenticated;
grant execute on function public.acct_grant_upload(uuid,text,integer) to service_role;
revoke execute on function public.acct_file_stored(uuid,text) from public, anon, authenticated;
grant execute on function public.acct_file_stored(uuid,text) to service_role;
revoke execute on function public.acct_gc_candidates() from public, anon, authenticated;
grant execute on function public.acct_gc_candidates() to service_role;
revoke execute on function public.acct_gc_done(jsonb) from public, anon, authenticated;
grant execute on function public.acct_gc_done(jsonb) to service_role;
revoke execute on function public.acct_my_household() from public, anon, authenticated;
grant execute on function public.acct_my_household() to authenticated, service_role;
revoke execute on function public.acct_call_gc() from public, anon, authenticated;
grant execute on function public.acct_call_gc() to service_role;

-- 5. The policies: signed-in callers read their own household.
create policy acct_households_select on public.acct_households for select to authenticated
using (owner = (select auth.uid()));
create policy acct_devices_select on public.acct_devices for select to authenticated
using (household_id = (select public.acct_my_household()));
create policy acct_records_select on public.acct_records for select to authenticated
using (household_id = (select public.acct_my_household()));
create policy acct_heads_select on public.acct_heads for select to authenticated
using (household_id = (select public.acct_my_household()));
create policy acct_files_select on public.acct_files for select to authenticated
using (household_id = (select public.acct_my_household()));

-- 6. Realtime holds the heads table by its id, so the rename keeps it there; added only
-- when it is missing.
do $do$
begin
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'acct_heads') then
    alter publication supabase_realtime add table public.acct_heads;
  end if;
end $do$;

-- 7. The file bucket: private, 5 MB each, read only by the owner's household folder.
insert into storage.buckets (id, name, public, file_size_limit)
  values ('account-files', 'account-files', false, 5242880)
  on conflict (id) do update set public = false, file_size_limit = 5242880;

create policy acct_files_read on storage.objects for select to authenticated
using (bucket_id = 'account-files'
       and (storage.foldername(name))[1] = (select public.acct_my_household())::text);

-- 8. The clean-up schedule, under its new names.
do $do$
begin
  perform cron.schedule('acct-purge', '17 3 * * *', $$select public.acct_purge()$$);
  perform cron.schedule('acct-gc', '47 3 * * *', $$select public.acct_call_gc()$$);
end $do$;
