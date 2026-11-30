-- A household under the names before 20261201000016 (hs_*):
-- the rename has to keep every row (account task 3.5).
insert into auth.users (id, email) values ('11111111-1111-4111-8111-111111111111', 'seed@example.org');
insert into public.hs_households (id, owner) values ('22222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111');
insert into public.hs_heads (household_id) values ('22222222-2222-4222-8222-222222222222');
insert into public.hs_devices (household_id, id, name, kind) values ('22222222-2222-4222-8222-222222222222', '33333333-3333-4333-8333-333333333333', 'Den', 'tv');
insert into public.hs_records (household_id, kind, key, data, changed_at, changed_by, seq) values ('22222222-2222-4222-8222-222222222222', 'profile', 'p1', '{"name":"Kids"}', now(), '33333333-3333-4333-8333-333333333333', nextval('hs_seq')), ('22222222-2222-4222-8222-222222222222', 'channel', 'p1/c1', null, now(), '33333333-3333-4333-8333-333333333333', nextval('hs_seq'));
insert into public.hs_files (household_id, sha256, size, stored) values ('22222222-2222-4222-8222-222222222222', repeat('a', 64), 10, true);
