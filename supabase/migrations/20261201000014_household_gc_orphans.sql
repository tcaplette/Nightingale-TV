-- household-sync D12: household-gc also removes stored objects no hs_files row
-- accounts for. Deleting an account outside the app (the dashboard, the Auth
-- admin API) cascades its household's rows but not its Storage objects; without
-- this they would stay in the bucket for good.

create or replace function public.hs_gc_candidates() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x), '[]'::jsonb) from (
    -- Files no live file record names, older than a day (so a file uploaded
    -- just before its record is kept), which includes uploads that never
    -- finished.
    select jsonb_build_object('household_id', f.household_id::text, 'sha256', f.sha256) as x
      from public.hs_files f
     where f.created_at < now() - interval '1 day'
       and not exists (select 1 from public.hs_records r
                        where r.household_id = f.household_id and r.kind = 'file' and r.data is not null
                          and r.data->>'sha256' = f.sha256)
    union all
    -- Objects with no hs_files row: their household is gone.
    select jsonb_build_object('household_id', split_part(o.name, '/', 1), 'sha256', split_part(o.name, '/', 2))
      from storage.objects o
     where o.bucket_id = 'household-files' and o.created_at < now() - interval '1 day'
       and not exists (select 1 from public.hs_files f
                        where f.household_id::text = split_part(o.name, '/', 1)
                          and f.sha256 = split_part(o.name, '/', 2))
  ) t
$$;

create or replace function public.hs_gc_done(p_removed jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from public.hs_files f
   using jsonb_array_elements(coalesce(p_removed, '[]'::jsonb)) x
   where f.household_id::text = x->>'household_id' and f.sha256 = x->>'sha256';
  -- The counters, from the rows that are left.
  update public.hs_households hh
     set file_bytes = coalesce(t.bytes, 0), file_count = coalesce(t.n, 0)
    from (select h2.id, sum(f.size) as bytes, count(f.sha256) as n
            from public.hs_households h2 left join public.hs_files f on f.household_id = h2.id
           group by h2.id) t
   where hh.id = t.id and (hh.file_bytes, hh.file_count) is distinct from (coalesce(t.bytes, 0), coalesce(t.n, 0));
end $$;

revoke execute on function public.hs_gc_candidates(), public.hs_gc_done(jsonb) from public, anon, authenticated;
grant execute on function public.hs_gc_candidates(), public.hs_gc_done(jsonb) to service_role;
