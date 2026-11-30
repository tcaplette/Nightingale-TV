-- household-sync D6: two changes from one device at the same time (a frozen
-- or clamped clock) apply in the order sent; only a strictly newer change, or
-- a tie with a higher device id, beats one.

-- Applies one change under the household's lock; the caller holds the lock.
-- Returns the new seq, or null when a newer change is already there. Internal.
create or replace function public.hs_apply(h uuid, p_device uuid, p_kind text, p_key text, p_data jsonb, p_at timestamptz)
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
  -- every device agrees (D6). The same device at the same time is its own
  -- later change, which applies.
  if found and (old.changed_at, old.changed_by) > (p_at, p_device) then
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
revoke execute on function public.hs_apply(uuid, uuid, text, text, jsonb, timestamptz) from public, anon, authenticated;
