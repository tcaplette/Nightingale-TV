-- household-sync: the functions every write goes through (sync-backend,
-- design D2, D4, D6, D7, D11, D14). Each is security definer with a fixed
-- search_path, and checks that the caller owns the household and that the
-- device is one of its devices. Errors are raised as their message text so
-- the app can tell them apart:
--   hs_device_removed     the device isn't in the household (removed, or the
--                         household was deleted): the device signs out
--   hs_limit:records      the household's records are full (D11)
--   hs_limit:files        its stored files are full
--   hs_limit:devices      it has 10 devices
--   hs_bad_request        a malformed call

-- The schema version the app checks before using a backend (D2). Raised when
-- a migration changes what the app relies on.
create function public.hs_schema_version() returns integer
language sql immutable security definer set search_path = public as $$ select 1 $$;

-- The backend's clock, for the client's offset (D6).
create function public.hs_now() returns timestamptz
language sql stable security definer set search_path = public as $$ select now() $$;

-- The caller's household, after checking the device belongs to it. Internal.
create function public.hs_household_for(p_device uuid) returns uuid
language plpgsql stable security definer set search_path = public as $$
declare
  h uuid;
begin
  select id into h from public.hs_households where owner = (select auth.uid());
  if h is null or not exists (select 1 from public.hs_devices where household_id = h and id = p_device) then
    raise exception 'hs_device_removed' using errcode = 'P0001';
  end if;
  return h;
end $$;

-- Signs a device in: makes the caller's household on first use, adds or
-- updates the device, and says what the household holds (D14).
--   → {household_id, created, head, purged_seq, live_count}
create function public.hs_register_device(p_device uuid, p_name text, p_kind text, p_app_version text default '')
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me uuid := (select auth.uid());
  h uuid;
  made boolean := false;
  n integer;
begin
  if me is null then raise exception 'hs_bad_request' using errcode = 'P0001'; end if;
  select id into h from public.hs_households where owner = me;
  if h is null then
    insert into public.hs_households (owner) values (me)
      on conflict (owner) do nothing
      returning id into h;
    if h is null then
      select id into h from public.hs_households where owner = me;
    else
      made := true;
      insert into public.hs_heads (household_id) values (h);
    end if;
  end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  if not exists (select 1 from public.hs_devices where household_id = h and id = p_device) then
    select count(*) into n from public.hs_devices where household_id = h;
    if n >= 10 then raise exception 'hs_limit:devices' using errcode = 'P0001'; end if;
  end if;
  insert into public.hs_devices (household_id, id, name, kind, app_version, last_seen)
    values (h, p_device, left(coalesce(nullif(btrim(p_name), ''), 'Device'), 60), p_kind,
            left(coalesce(p_app_version, ''), 40), now())
    on conflict (household_id, id) do update
      set name = excluded.name, kind = excluded.kind, app_version = excluded.app_version, last_seen = now();
  return jsonb_build_object(
    'household_id', h,
    'created', made,
    'head', (select seq from public.hs_heads where household_id = h),
    'purged_seq', (select purged_seq from public.hs_households where id = h),
    'live_count', (select count(*) from public.hs_records where household_id = h and data is not null));
end $$;

-- Applies one change under the household's lock; the caller holds the lock.
-- Returns the new seq, or null when a newer change is already there. Internal.
create function public.hs_apply(h uuid, p_device uuid, p_kind text, p_key text, p_data jsonb, p_at timestamptz)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  d jsonb := case when p_data is null or jsonb_typeof(p_data) = 'null' then null else p_data end;
  sz integer := coalesce(pg_column_size(d), 0);
  old record;
  s bigint;
begin
  if p_kind is null or p_kind !~ '^[a-z_]{1,30}$' or p_key is null or char_length(p_key) not between 1 and 300 then
    raise exception 'hs_bad_request' using errcode = 'P0001';
  end if;
  if sz > 1048576 then raise exception 'hs_limit:records' using errcode = 'P0001'; end if;
  select changed_at, changed_by, size into old
    from public.hs_records where household_id = h and kind = p_kind and key = p_key;
  -- Newest by the backend's clock wins; ties go to the higher device id, so
  -- every device agrees (D6).
  if found and (old.changed_at, old.changed_by) >= (p_at, p_device) then
    return null;
  end if;
  s := nextval('public.hs_seq');
  insert into public.hs_records (household_id, kind, key, data, changed_at, changed_by, seq, size)
    values (h, p_kind, p_key, d, p_at, p_device, s, sz)
    on conflict (household_id, kind, key) do update
      set data = excluded.data, changed_at = excluded.changed_at, changed_by = excluded.changed_by,
          seq = excluded.seq, size = excluded.size;
  update public.hs_households
     set record_bytes = record_bytes + sz - coalesce(old.size, 0),
         record_count = record_count + case when old.changed_at is null then 1 else 0 end
   where id = h;
  return s;
end $$;

-- After a batch: the limits, then the Realtime nudge. Internal.
create function public.hs_finish(h uuid) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  hh record;
  head bigint;
begin
  select record_bytes, record_count into hh from public.hs_households where id = h;
  if hh.record_bytes > 20971520 or hh.record_count > 50000 then
    raise exception 'hs_limit:records' using errcode = 'P0001';
  end if;
  select coalesce(max(seq), 0) into head from public.hs_records where household_id = h;
  update public.hs_heads set seq = head, at = now() where household_id = h and seq <> head;
  return head;
end $$;

-- Sends up to 500 changes, each {kind, key, data, made_at} (data null to
-- delete). made_at is the device's clock plus its offset, clamped to the
-- backend's clock plus 60 s (D6). All or nothing: a limit rolls the whole
-- batch back.
--   → {applied: [{kind, key, seq}], ignored: [{kind, key}], head}
create function public.hs_push(p_device uuid, p_changes jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  h uuid := public.hs_household_for(p_device);
  c jsonb;
  at_ timestamptz;
  s bigint;
  applied jsonb := '[]'::jsonb;
  ignored jsonb := '[]'::jsonb;
begin
  if jsonb_typeof(p_changes) is distinct from 'array' or jsonb_array_length(p_changes) > 500 then
    raise exception 'hs_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  for c in select value from jsonb_array_elements(p_changes) loop
    begin
      at_ := least(coalesce((c->>'made_at')::timestamptz, now()), now() + interval '60 seconds');
    exception when others then
      raise exception 'hs_bad_request' using errcode = 'P0001';
    end;
    s := public.hs_apply(h, p_device, c->>'kind', c->>'key', c->'data', at_);
    if s is null then
      ignored := ignored || jsonb_build_object('kind', c->>'kind', 'key', c->>'key');
    else
      applied := applied || jsonb_build_object('kind', c->>'kind', 'key', c->>'key', 'seq', s);
    end if;
  end loop;
  return jsonb_build_object('applied', applied, 'ignored', ignored, 'head', public.hs_finish(h));
end $$;

-- Replace it with this device's setup (D14): after the device pushed its
-- whole setup stamped at p_at, every live item not in p_keep
-- ([[kind, key], …]) and older than p_at gets a deletion marker, in one
-- transaction. Other devices then pull the replacement as ordinary changes.
--   → {deleted, head}
create function public.hs_replace(p_device uuid, p_keep jsonb, p_at timestamptz) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  h uuid := public.hs_household_for(p_device);
  at_ timestamptz := least(coalesce(p_at, now()), now() + interval '60 seconds');
  r record;
  n integer := 0;
begin
  if jsonb_typeof(p_keep) is distinct from 'array' then
    raise exception 'hs_bad_request' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  for r in
    select rec.kind, rec.key from public.hs_records rec
     where rec.household_id = h and rec.data is not null
       and not exists (select 1 from jsonb_array_elements(p_keep) k
                        where k->>0 = rec.kind and k->>1 = rec.key)
  loop
    if public.hs_apply(h, p_device, r.kind, r.key, null, at_) is not null then
      n := n + 1;
    end if;
  end loop;
  return jsonb_build_object('deleted', n, 'head', public.hs_finish(h));
end $$;

-- Changes after p_since, in seq order (D7): up to p_limit rows (at most 1000)
-- and about 4 MB. A full fetch (p_since 0) leaves deletion markers out. A
-- device behind the purge (p_since below purged_seq) gets reset instead and
-- fetches everything again.
--   → {rows: [{kind, key, data, changed_at, changed_by, created_at, seq}], more, head, reset}
create function public.hs_pull(p_device uuid, p_since bigint, p_limit integer default 1000) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  h uuid := public.hs_household_for(p_device);
  lim integer := least(greatest(coalesce(p_limit, 1000), 1), 1000);
  since bigint := greatest(coalesce(p_since, 0), 0);
  head bigint;
  purged bigint;
  rows_ jsonb;
  taken integer;
  left_ boolean;
begin
  select seq into head from public.hs_heads where household_id = h;
  select purged_seq into purged from public.hs_households where id = h;
  if since > 0 and since < purged then
    return jsonb_build_object('rows', '[]'::jsonb, 'more', false, 'head', head, 'reset', true);
  end if;
  with page as (
    select r.kind, r.key, r.data, r.changed_at, r.changed_by, r.created_at, r.seq,
           sum(r.size) over (order by r.seq) - r.size as before
      from public.hs_records r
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
end $$;

-- The device is still here; at most every 5 minutes from the app (D7).
create function public.hs_touch(p_device uuid, p_app_version text default null) returns void
language plpgsql security definer set search_path = public as $$
declare
  h uuid := public.hs_household_for(p_device);
begin
  update public.hs_devices
     set last_seen = now(), app_version = coalesce(left(p_app_version, 40), app_version)
   where household_id = h and id = p_device;
end $$;

-- The household's devices, for Devices.
create function public.hs_devices_list(p_device uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  h uuid := public.hs_household_for(p_device);
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
           'id', id, 'name', name, 'kind', kind, 'app_version', app_version, 'last_seen', last_seen)
           order by last_seen desc)
      from public.hs_devices where household_id = h), '[]'::jsonb);
end $$;

-- Removes a device from the household (Devices → Remove, or a device signing
-- itself out). The removed device is told hs_device_removed on its next call.
create function public.hs_remove_device(p_device uuid, p_target uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  h uuid := public.hs_household_for(p_device);
begin
  delete from public.hs_devices where household_id = h and id = p_target;
end $$;

-- Deletion markers older than 90 days go; purged_seq remembers the highest
-- seq removed, so a device away longer fetches everything again (D13). Run
-- daily by pg_cron.
create function public.hs_purge() returns integer
language plpgsql security definer set search_path = public as $$
declare
  n integer;
begin
  with gone as (
    delete from public.hs_records
     where data is null and changed_at < now() - interval '90 days'
    returning household_id, seq
  ), per as (
    select household_id, max(seq) as top, count(*) as cnt from gone group by household_id
  )
  update public.hs_households hh
     set purged_seq = greatest(hh.purged_seq, per.top),
         record_count = hh.record_count - per.cnt
    from per where hh.id = per.household_id;
  get diagnostics n = row_count;
  return n;
end $$;

-- An upload household-upload asks for (D12), after it checked the bytes'
-- sha256 and size itself: checks the file limits and records the file, which
-- counts towards them from now on. Service role only.
--   → {household_id, status: 'exists' | 'granted', stored}
create function public.hs_grant_upload(p_user uuid, p_sha256 text, p_size integer) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  h uuid;
  hh record;
begin
  select id into h from public.hs_households where owner = p_user;
  if h is null then raise exception 'hs_device_removed' using errcode = 'P0001'; end if;
  if p_sha256 is null or p_sha256 !~ '^[0-9a-f]{64}$' or p_size is null or p_size < 1 then
    raise exception 'hs_bad_request' using errcode = 'P0001';
  end if;
  if p_size > 5242880 then raise exception 'hs_limit:files' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtext(h::text));
  if exists (select 1 from public.hs_files where household_id = h and sha256 = p_sha256) then
    return jsonb_build_object('household_id', h, 'status', 'exists',
      'stored', (select stored from public.hs_files where household_id = h and sha256 = p_sha256));
  end if;
  select file_bytes, file_count into hh from public.hs_households where id = h;
  if hh.file_count + 1 > 300 or hh.file_bytes + p_size > 52428800 then
    raise exception 'hs_limit:files' using errcode = 'P0001';
  end if;
  insert into public.hs_files (household_id, sha256, size) values (h, p_sha256, p_size);
  update public.hs_households set file_bytes = file_bytes + p_size, file_count = file_count + 1 where id = h;
  return jsonb_build_object('household_id', h, 'status', 'granted', 'stored', false);
end $$;

-- household-upload stored the object. Service role only.
create function public.hs_file_stored(p_household uuid, p_sha256 text) returns void
language sql security definer set search_path = public as $$
  update public.hs_files set stored = true where household_id = p_household and sha256 = p_sha256
$$;

-- What household-gc removes (D12): files no live file record names, older
-- than a day (so a file uploaded just before its record is kept), which
-- includes uploads that never finished. Service role only.
--   → [{household_id, sha256}]
create function public.hs_gc_candidates() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('household_id', f.household_id, 'sha256', f.sha256)), '[]'::jsonb)
    from public.hs_files f
   where f.created_at < now() - interval '1 day'
     and not exists (select 1 from public.hs_records r
                      where r.household_id = f.household_id and r.kind = 'file' and r.data is not null
                        and r.data->>'sha256' = f.sha256)
$$;

-- household-gc removed these files' objects (or found none): forget them and
-- put the counters right. Service role only.
create function public.hs_gc_done(p_removed jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from public.hs_files f
   using jsonb_array_elements(coalesce(p_removed, '[]'::jsonb)) x
   where f.household_id = (x->>'household_id')::uuid and f.sha256 = x->>'sha256';
  -- The counters, from the rows that are left.
  update public.hs_households hh
     set file_bytes = coalesce(t.bytes, 0), file_count = coalesce(t.n, 0)
    from (select h2.id, sum(f.size) as bytes, count(f.sha256) as n
            from public.hs_households h2 left join public.hs_files f on f.household_id = h2.id
           group by h2.id) t
   where hh.id = t.id and (hh.file_bytes, hh.file_count) is distinct from (coalesce(t.bytes, 0), coalesce(t.n, 0));
end $$;

-- Who may call what. Postgres grants execute to everyone by default.
revoke execute on function
  public.hs_schema_version(), public.hs_now(), public.hs_household_for(uuid),
  public.hs_register_device(uuid, text, text, text), public.hs_apply(uuid, uuid, text, text, jsonb, timestamptz),
  public.hs_finish(uuid), public.hs_push(uuid, jsonb), public.hs_replace(uuid, jsonb, timestamptz),
  public.hs_pull(uuid, bigint, integer), public.hs_touch(uuid, text), public.hs_devices_list(uuid),
  public.hs_remove_device(uuid, uuid), public.hs_purge(), public.hs_grant_upload(uuid, text, integer),
  public.hs_gc_candidates(), public.hs_gc_done(jsonb), public.hs_file_stored(uuid, text)
  from public, anon, authenticated;
-- Anyone may ask the schema version (the app checks a backend before signing in).
grant execute on function public.hs_schema_version() to anon, authenticated;
grant execute on function
  public.hs_now(), public.hs_register_device(uuid, text, text, text), public.hs_push(uuid, jsonb),
  public.hs_replace(uuid, jsonb, timestamptz), public.hs_pull(uuid, bigint, integer), public.hs_touch(uuid, text),
  public.hs_devices_list(uuid), public.hs_remove_device(uuid, uuid)
  to authenticated;
grant execute on function
  public.hs_grant_upload(uuid, text, integer), public.hs_gc_candidates(), public.hs_gc_done(jsonb),
  public.hs_file_stored(uuid, text), public.hs_purge()
  to service_role;
