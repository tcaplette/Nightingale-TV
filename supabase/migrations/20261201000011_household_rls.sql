-- household-sync: row-level security, privileges, Realtime and the file
-- bucket (sync-backend, design D4, D12). The publishable key is in every
-- build, so these rules are the protection.

alter table public.hs_households enable row level security;
alter table public.hs_devices    enable row level security;
alter table public.hs_records    enable row level security;
alter table public.hs_heads      enable row level security;
alter table public.hs_files      enable row level security;

-- Anonymous callers get nothing (only hs_schema_version, granted with it).
revoke all on public.hs_households, public.hs_devices, public.hs_records, public.hs_heads, public.hs_files
  from anon;
-- Signed-in callers read their own household; every write goes through the
-- hs_* functions.
revoke insert, update, delete, truncate, references, trigger
  on public.hs_households, public.hs_devices, public.hs_records, public.hs_heads, public.hs_files
  from authenticated;
revoke all on sequence public.hs_seq from anon, authenticated;

create function public.hs_my_household() returns uuid
language sql stable security definer set search_path = public as $$
  select id from public.hs_households where owner = (select auth.uid())
$$;
revoke execute on function public.hs_my_household() from public, anon;
grant execute on function public.hs_my_household() to authenticated;

create policy hs_households_select on public.hs_households for select to authenticated
using (owner = (select auth.uid()));
create policy hs_devices_select on public.hs_devices for select to authenticated
using (household_id = (select public.hs_my_household()));
create policy hs_records_select on public.hs_records for select to authenticated
using (household_id = (select public.hs_my_household()));
create policy hs_heads_select on public.hs_heads for select to authenticated
using (household_id = (select public.hs_my_household()));
create policy hs_files_select on public.hs_files for select to authenticated
using (household_id = (select public.hs_my_household()));

-- Realtime: a change to the household's head makes its devices pull (D7).
-- hs_heads rows are only ever updated (Realtime can't check RLS on deletes).
alter publication supabase_realtime add table public.hs_heads;

-- Stored files: private, 5 MB each. Read: the owner's household folder only.
-- No insert, update or delete policy: uploads come through household-upload's
-- signed URLs, deletes through household-gc and delete-household.
insert into storage.buckets (id, name, public, file_size_limit)
  values ('household-files', 'household-files', false, 5242880)
  on conflict (id) do update set public = false, file_size_limit = 5242880;

create policy hs_files_read on storage.objects for select to authenticated
using (bucket_id = 'household-files'
       and (storage.foldername(name))[1] = (select public.hs_my_household())::text);
