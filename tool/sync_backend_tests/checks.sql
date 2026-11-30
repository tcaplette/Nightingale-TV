-- Account backend checks (account-backend; account task 3.5, 2026-11-29-household-sync task 2.6).
-- Run by run.sh as postgres after every migration, in a throwaway database.
-- Users are simulated the way PostgREST does it: role authenticated (or anon)
-- and request.jwt.claims. Each check prints "ok: …"; the first failure stops
-- the run (ON_ERROR_STOP).
\set ON_ERROR_STOP on
\set QUIET on
\pset tuples_only on
\pset format unaligned

-- ---- helpers (session-local) ------------------------------------------------
create function pg_temp.ok(what text) returns text language sql as $$ select 'ok: ' || what $$;

-- Runs sql and fails unless it raises an error matching pattern.
create function pg_temp.refused(sql text, pattern text) returns void language plpgsql as $$
declare raised text;
begin
  begin
    execute sql;
  exception when others then
    raised := sqlerrm;
  end;
  if raised is null then raise exception 'FAIL: not refused: %', sql; end if;
  if raised not like pattern then raise exception 'FAIL: % refused with "%", wanted "%"', sql, raised, pattern; end if;
end $$;

create function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FAIL: %', what; end if;
end $$;

insert into auth.users (id, email) values
  ('aaaaaaaa-0000-4000-8000-000000000000', 'household-a@example.org'),
  ('bbbbbbbb-0000-4000-8000-000000000000', 'household-b@example.org');

-- ---- the schema version answers anyone --------------------------------------
begin;
set local role anon;
select pg_temp.check(public.acct_schema_version() = 2, 'anon reads the schema version');
commit;
select pg_temp.ok('acct_schema_version answers anonymously');

-- ---- anonymous callers get nothing else -------------------------------------
begin;
set local role anon;
select pg_temp.refused('select * from public.acct_records', 'permission denied%');
select pg_temp.refused('select * from public.acct_households', 'permission denied%');
select pg_temp.refused('select public.acct_now()', 'permission denied%');
select pg_temp.refused($$select public.acct_register_device(gen_random_uuid(), 'x', 'tv')$$, 'permission denied%');
commit;
select pg_temp.ok('anonymous callers can read and call nothing else');

-- ---- first sign-ins make one household each ---------------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.check((public.acct_register_device('aaaaaaaa-0000-4000-8000-0000000000a1', 'Living room', 'tv', '9.9.9')->>'created')::boolean,
  'A''s first device makes the household');
select pg_temp.check(not (public.acct_register_device('aaaaaaaa-0000-4000-8000-0000000000a2', 'Bedroom', 'tv')->>'created')::boolean,
  'A''s second device joins it');
commit;
begin;
select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_register_device('bbbbbbbb-0000-4000-8000-0000000000b1', 'Den', 'linux');
commit;
select pg_temp.check((select count(*) from public.acct_households) = 2, 'one household per account');
select pg_temp.check((select count(*) from public.acct_devices where household_id =
  (select id from public.acct_households where owner = 'aaaaaaaa-0000-4000-8000-000000000000')) = 2, 'A has two devices');
select pg_temp.ok('one household per account; two TVs with one email share it');

-- ---- pushes, newest-wins, a late older change, ties -------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.check(jsonb_array_length(public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1', jsonb_build_array(
  jsonb_build_object('kind','channel','key','p1/c7','data','{"name":"News"}'::jsonb,'made_at','2026-11-01T10:05:00Z'),
  jsonb_build_object('kind','setting','key','p1/onScreenClock','data','true'::jsonb,'made_at','2026-11-01T10:00:00Z')))->'applied') = 2,
  'two changes applied');
-- A change made at 10:00 that arrives after the 10:05 one is ignored.
select pg_temp.check(jsonb_array_length(public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','channel','key','p1/c7','data','{"name":"Old"}'::jsonb,'made_at','2026-11-01T10:00:00Z')))->'ignored') = 1,
  'the late older change is ignored');
-- A newer one wins.
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','channel','key','p1/c7','data','{"name":"Headlines"}'::jsonb,'made_at','2026-11-01T10:06:00Z')));
-- The same time from two devices: the higher device id wins, on every device.
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','block','key','p1/b1','data','{"v":"a2"}'::jsonb,'made_at','2026-11-01T11:00:00Z')));
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1', jsonb_build_array(
  jsonb_build_object('kind','block','key','p1/b1','data','{"v":"a1"}'::jsonb,'made_at','2026-11-01T11:00:00Z')));
commit;
select pg_temp.check((select data->>'name' from public.acct_records where key = 'p1/c7') = 'Headlines', 'the newest change wins');
select pg_temp.check((select data->>'v' from public.acct_records where key = 'p1/b1') = 'a2', 'a tie goes to the higher device id');
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
-- The same device twice at the same time: its later change applies.
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','block','key','p1/b1','data','{"v":"a2 again"}'::jsonb,'made_at','2026-11-01T11:00:00Z')));
commit;
select pg_temp.check((select data->>'v' from public.acct_records where key = 'p1/b1') = 'a2 again', 'the same device at the same time applies in order');
select pg_temp.check((select seq from public.acct_heads h join public.acct_households hh on hh.id = h.household_id
  where hh.owner = 'aaaaaaaa-0000-4000-8000-000000000000') = (select max(seq) from public.acct_records), 'the head follows the latest seq');
select pg_temp.ok('newest-wins, including a late older change, and ties');

-- ---- an edited item outlives an older delete --------------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1', jsonb_build_array(
  jsonb_build_object('kind','channel','key','p1/c9','data',null,'made_at','2026-11-01T12:00:00Z')));
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','channel','key','p1/c9','data','{"name":"Renamed"}'::jsonb,'made_at','2026-11-01T12:01:00Z')));
commit;
select pg_temp.check((select data->>'name' from public.acct_records where key = 'p1/c9') = 'Renamed', 'the later rename wins over the delete');
select pg_temp.ok('a delete counts as a change; a later edit wins');

-- ---- the fast-clock clamp ---------------------------------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1', jsonb_build_array(
  jsonb_build_object('kind','setting','key','p1/fast','data','"an hour ahead"'::jsonb,'made_at',(now() + interval '1 hour')::text)));
select pg_temp.check((select changed_at from public.acct_records where key = 'p1/fast') <= now() + interval '60 seconds',
  'a change an hour ahead is dated by the backend''s clock');
-- Another device's change a little later still wins.
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','setting','key','p1/fast','data','"a minute later"'::jsonb,'made_at',(now() + interval '61 seconds')::text)));
select pg_temp.check((select data #>> '{}' from public.acct_records where key = 'p1/fast') = 'a minute later', 'the later change wins');
commit;
select pg_temp.ok('the fast-clock clamp');

-- ---- RLS isolation between two households -----------------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_push('bbbbbbbb-0000-4000-8000-0000000000b1', jsonb_build_array(
  jsonb_build_object('kind','profile','key','pb','data','{"name":"B"}'::jsonb)));
select pg_temp.check((select count(*) from public.acct_households) = 1, 'B sees one household');
select pg_temp.check((select count(*) from public.acct_records) = 1, 'B sees only its own record');
select pg_temp.check((select count(*) from public.acct_devices) = 1, 'B sees only its own device');
select pg_temp.check((select count(*) from public.acct_heads) = 1, 'B sees only its own head');
select pg_temp.check(not exists (select 1 from public.acct_records where key like 'p1/%'), 'none of A''s records');
commit;
select pg_temp.ok('RLS isolation between two households');

-- ---- direct writes, and writes into another household, are refused ----------
begin;
select set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.refused($$insert into public.acct_records (household_id, kind, key, data, changed_at, changed_by, seq)
  values ((select id from public.acct_households limit 1), 'channel', 'x', '{}', now(), gen_random_uuid(), 1)$$, 'permission denied%');
select pg_temp.refused($$update public.acct_households set record_count = 0$$, 'permission denied%');
select pg_temp.refused($$delete from public.acct_devices$$, 'permission denied%');
select pg_temp.refused($$select nextval('public.acct_seq')$$, 'permission denied%');
-- A's device id from B's account: not one of B's devices.
select pg_temp.refused($$select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1', '[{"kind":"channel","key":"p1/c7","data":{"name":"B was here"}}]')$$, 'acct_device_removed%');
select pg_temp.refused($$select public.acct_remove_device('aaaaaaaa-0000-4000-8000-0000000000a1', 'aaaaaaaa-0000-4000-8000-0000000000a2')$$, 'acct_device_removed%');
-- Files: only account-upload (service role) grants uploads; no insert policy on the bucket.
select pg_temp.refused($$select public.acct_grant_upload('bbbbbbbb-0000-4000-8000-000000000000', repeat('a', 64), 10)$$, 'permission denied%');
select pg_temp.refused($$insert into storage.objects (bucket_id, name) values ('account-files',
  (select id::text from public.acct_households where owner = 'aaaaaaaa-0000-4000-8000-000000000000') || '/' || repeat('b', 64))$$,
  'new row violates row-level security%');
commit;
select pg_temp.check((select data->>'name' from public.acct_records where key = 'p1/c7') = 'Headlines', 'A''s household is unchanged');
select pg_temp.ok('direct writes and writes into another household are refused');

-- ---- pulls: seq order, paging, full fetch ----------------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1', jsonb_build_array(
  jsonb_build_object('kind','channel','key','p1/gone','data',null)));
select pg_temp.check((public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 0)->'rows') @? '$[*] ? (@.key == "p1/gone")' = false,
  'a full fetch leaves deletion markers out');
select pg_temp.check(jsonb_array_length(public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 0, 2)->'rows') = 2
  and (public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 0, 2)->>'more')::boolean, 'pages of two, with more');
select pg_temp.check((public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 1)->'rows') @? '$[*] ? (@.key == "p1/gone")',
  'catching up brings deletion markers');
select pg_temp.check((select bool_and((r->>'seq')::bigint > lag) from (
    select r, lag((r->>'seq')::bigint, 1, 0) over () as lag
      from jsonb_array_elements(public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 0)->'rows') r) x), 'rows come in seq order');
commit;
select pg_temp.ok('pulls in seq order, paged, with a full fetch');

-- ---- limits: records, a row over 1 MB, files, the 11th device ---------------
-- Records: a household at 50,000 rows refuses a new one, and the batch is undone.
update public.acct_households set record_count = 50000 where owner = 'aaaaaaaa-0000-4000-8000-000000000000';
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.refused($$select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1',
  '[{"kind":"channel","key":"p1/new1","data":{"n":1}},{"kind":"channel","key":"p1/new2","data":{"n":2}}]')$$, 'acct_limit:records%');
commit;
select pg_temp.check(not exists (select 1 from public.acct_records where key in ('p1/new1', 'p1/new2')), 'the refused batch left nothing');
update public.acct_households set record_count = (select count(*) from public.acct_records r where r.household_id = acct_households.id)
  where owner = 'aaaaaaaa-0000-4000-8000-000000000000';
-- 20 MB of records.
update public.acct_households set record_bytes = 20971000 where owner = 'aaaaaaaa-0000-4000-8000-000000000000';
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.refused($$select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1',
  jsonb_build_array(jsonb_build_object('kind','channel','key','p1/big','data',jsonb_build_object('p', repeat(md5('x'), 40)))))$$,
  'acct_limit:records%');
commit;
update public.acct_households set record_bytes = (select coalesce(sum(size), 0) from public.acct_records r where r.household_id = acct_households.id)
  where owner = 'aaaaaaaa-0000-4000-8000-000000000000';
-- One row over 1 MB (after compression): incompressible text.
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.refused($$select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a1',
  jsonb_build_array(jsonb_build_object('kind','channel','key','p1/huge','data',jsonb_build_object('p',
    (select string_agg(encode(sha256(i::text::bytea), 'base64'), '') from generate_series(1, 40000) i)))))$$,
  'acct_limit:records%');
commit;
-- Files: 6 MB is refused, and so is the 301st file and the 51st MB.
select pg_temp.refused($$select public.acct_grant_upload('aaaaaaaa-0000-4000-8000-000000000000', repeat('c', 64), 6291456)$$, 'acct_limit:files%');
select pg_temp.check(public.acct_grant_upload('aaaaaaaa-0000-4000-8000-000000000000', repeat('c', 64), 1000)->>'status' = 'granted', 'a small file is granted');
select pg_temp.check(public.acct_grant_upload('aaaaaaaa-0000-4000-8000-000000000000', repeat('c', 64), 1000) @> '{"status":"exists","stored":false}',
  'the same file again is already granted, not yet stored');
select public.acct_file_stored((select id from public.acct_households where owner = 'aaaaaaaa-0000-4000-8000-000000000000'), repeat('c', 64));
select pg_temp.check(public.acct_grant_upload('aaaaaaaa-0000-4000-8000-000000000000', repeat('c', 64), 1000) @> '{"status":"exists","stored":true}',
  'once stored, it needs no upload');
update public.acct_households set file_count = 300 where owner = 'aaaaaaaa-0000-4000-8000-000000000000';
select pg_temp.refused($$select public.acct_grant_upload('aaaaaaaa-0000-4000-8000-000000000000', repeat('d', 64), 1000)$$, 'acct_limit:files%');
update public.acct_households set file_count = 1, file_bytes = 52428000 where owner = 'aaaaaaaa-0000-4000-8000-000000000000';
select pg_temp.refused($$select public.acct_grant_upload('aaaaaaaa-0000-4000-8000-000000000000', repeat('d', 64), 1000)$$, 'acct_limit:files%');
select pg_temp.check((select count(*) from public.acct_files) = 1, 'the refused files left nothing');
-- Garbage collection fixes the counters from the rows.
select public.acct_gc_done('[]');
select pg_temp.check((select (file_count, file_bytes) = (1, 1000) from public.acct_households where owner = 'aaaaaaaa-0000-4000-8000-000000000000'),
  'acct_gc_done puts the file counters right');
-- Devices: the 11th is refused.
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_register_device(('aaaaaaaa-0000-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid, 'TV ' || i, 'tv')
  from generate_series(3, 10) i;
select pg_temp.check((select count(*) from public.acct_devices) = 10, 'ten devices');
select pg_temp.refused($$select public.acct_register_device('aaaaaaaa-0000-4000-8000-0000000000ff', 'Eleventh', 'phone')$$, 'acct_limit:devices%');
-- A known device signing in again is fine at ten.
select public.acct_register_device('aaaaaaaa-0000-4000-8000-0000000000a1', 'Living room', 'tv');
commit;
select pg_temp.ok('every limit, and the 11th device');

-- ---- a removed device is told so -------------------------------------------
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_remove_device('aaaaaaaa-0000-4000-8000-0000000000a1', 'aaaaaaaa-0000-4000-8000-000000000010');
select pg_temp.refused($$select public.acct_pull('aaaaaaaa-0000-4000-8000-000000000010', 0)$$, 'acct_device_removed%');
select pg_temp.refused($$select public.acct_touch('aaaaaaaa-0000-4000-8000-000000000010')$$, 'acct_device_removed%');
commit;
select pg_temp.ok('a removed device gets acct_device_removed');

-- ---- replace: everything not kept gets a deletion marker --------------------
-- Time passes: the fast-clock check left a change dated up to a minute ahead,
-- which a replace in the same minute would rightly lose to.
update public.acct_records set changed_at = changed_at - interval '2 minutes';
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select public.acct_push('aaaaaaaa-0000-4000-8000-0000000000a2', jsonb_build_array(
  jsonb_build_object('kind','profile','key','test','data','{"name":"Test"}'::jsonb)));
select pg_temp.check((public.acct_replace('aaaaaaaa-0000-4000-8000-0000000000a2', '[["profile","test"]]', now())->>'deleted')::int > 0,
  'replace marks the rest deleted');
select pg_temp.check((select array_agg(key) from public.acct_records where data is not null) = array['test'], 'only the kept item is live');
commit;
select pg_temp.ok('replace with this device''s setup');

-- ---- purge and reset --------------------------------------------------------
update public.acct_records set changed_at = now() - interval '91 days' where data is null;
select pg_temp.check(public.acct_purge() > 0, 'old markers purged');
begin;
select set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-4000-8000-000000000000","role":"authenticated"}', true) is null;
set local role authenticated;
select pg_temp.check((public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 1)->>'reset')::boolean, 'a device behind the purge is reset');
select pg_temp.check(not (public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 0)->>'reset')::boolean, 'a full fetch is never reset');
select pg_temp.check(jsonb_array_length(public.acct_pull('aaaaaaaa-0000-4000-8000-0000000000a2', 0)->'rows') = 1, 'the full fetch has the live item');
commit;
select pg_temp.check((select record_count from public.acct_households where owner = 'aaaaaaaa-0000-4000-8000-000000000000')
  = (select count(*) from public.acct_records r join public.acct_households h on h.id = r.household_id
      where h.owner = 'aaaaaaaa-0000-4000-8000-000000000000'), 'the purge keeps the record counter right');
select pg_temp.ok('purge of 90-day markers, and reset');

-- ---- Realtime, cron, privileges --------------------------------------------
select pg_temp.check(exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'acct_heads'),
  'acct_heads is in the Realtime publication');
select pg_temp.check((select count(*) from cron.job where jobname in ('acct-purge', 'acct-gc')) = 2, 'both clean-up jobs are scheduled');
select public.acct_call_gc();
select pg_temp.check((select count(*) from net.http_request_queue) = 0, 'the gc call does nothing until Vault has its address');
select pg_temp.check((select bool_and(relrowsecurity) from pg_class where relname like 'acct\_%' and relkind = 'r'),
  'every acct_ table has row-level security');
select pg_temp.ok('Realtime, the cron jobs and RLS on every table');

-- ---- garbage collection finds orphaned objects ------------------------------
-- An account deleted outside the app leaves its objects; a day later gc lists them.
insert into storage.objects (bucket_id, name, created_at) values
  ('account-files', '11111111-0000-4000-8000-000000000000/' || repeat('e', 64), now() - interval '2 days'),
  ('account-files', '11111111-0000-4000-8000-000000000000/' || repeat('f', 64), now());
select pg_temp.check(public.acct_gc_candidates() @> jsonb_build_array(jsonb_build_object(
  'household_id', '11111111-0000-4000-8000-000000000000', 'sha256', repeat('e', 64))), 'an old orphaned object is collected');
select pg_temp.check(not public.acct_gc_candidates() @> jsonb_build_array(jsonb_build_object(
  'household_id', '11111111-0000-4000-8000-000000000000', 'sha256', repeat('f', 64))), 'a fresh one is left a day');
select public.acct_gc_done(jsonb_build_array(jsonb_build_object('household_id', 'not-a-uuid', 'sha256', 'x')));
select pg_temp.ok('gc collects objects whose household is gone');

-- ---- Delete sharing account keeps the household (D16) ------------------------
insert into public.share_profiles (user_id, display_name, handle) values
  ('aaaaaaaa-0000-4000-8000-000000000000', 'Sam', 'sam_a'), ('bbbbbbbb-0000-4000-8000-000000000000', 'Tyler', 'tyler_b');
insert into public.friendships (user_a, user_b) values ('aaaaaaaa-0000-4000-8000-000000000000', 'bbbbbbbb-0000-4000-8000-000000000000');
insert into public.invites (code, owner, used_by) values ('ABCDEF', 'bbbbbbbb-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-000000000000');
select pg_temp.refused($$set local role authenticated; select public.share_delete_user_rows('aaaaaaaa-0000-4000-8000-000000000000')$$, 'permission denied%');
select pg_temp.check(public.share_delete_user_rows('aaaaaaaa-0000-4000-8000-000000000000') >= 3, 'Sharing rows removed');
select pg_temp.check(not exists (select 1 from public.share_profiles where user_id = 'aaaaaaaa-0000-4000-8000-000000000000')
  and not exists (select 1 from public.friendships), 'no share profile or friendship left');
select pg_temp.check((select used_by from public.invites where code = 'ABCDEF') is null, 'an invite A used is kept, without A');
select pg_temp.check(exists (select 1 from public.share_profiles where user_id = 'bbbbbbbb-0000-4000-8000-000000000000'), 'B''s profile is kept');
select pg_temp.check(exists (select 1 from auth.users where id = 'aaaaaaaa-0000-4000-8000-000000000000')
  and exists (select 1 from public.acct_households where owner = 'aaaaaaaa-0000-4000-8000-000000000000')
  and exists (select 1 from public.acct_records r join public.acct_households h on h.id = r.household_id
               where h.owner = 'aaaaaaaa-0000-4000-8000-000000000000'), 'the account and its household are kept');
select pg_temp.ok('Delete sharing account removes only Sharing''s rows');

-- ---- deleting a household cascades -----------------------------------------
select pg_temp.check((select count(*) from public.acct_records r join public.acct_households h on h.id = r.household_id
  where h.owner = 'bbbbbbbb-0000-4000-8000-000000000000') = 1, 'B has a record before');
create temp table b_household as select id from public.acct_households where owner = 'bbbbbbbb-0000-4000-8000-000000000000';
delete from public.acct_households where owner = 'bbbbbbbb-0000-4000-8000-000000000000';
select pg_temp.check(not exists (select 1 from public.acct_records where household_id in (select id from b_household))
  and not exists (select 1 from public.acct_devices where household_id in (select id from b_household))
  and not exists (select 1 from public.acct_heads where household_id in (select id from b_household))
  and not exists (select 1 from public.acct_files where household_id in (select id from b_household)),
  'no table holds a row of the deleted household');
-- Deleting the account deletes its household.
delete from auth.users where id = 'aaaaaaaa-0000-4000-8000-000000000000';
select pg_temp.check((select count(*) from public.acct_households) = 0 and (select count(*) from public.acct_records) = 0,
  'deleting the account deletes its household');
select pg_temp.ok('deleting a household, or its account, cascades');
