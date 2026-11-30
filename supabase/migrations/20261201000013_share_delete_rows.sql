-- household-sync D16: Delete sharing account while the same account holds a
-- household. The account stays (Household sync keeps using it), so Sharing's
-- rows are removed here instead of by the auth.users cascade.
--
-- Generic on purpose: every foreign key from a public table (other than the
-- household's hs_* tables) to auth.users is followed, with that key's own
-- action: on delete cascade deletes the row, on delete set null clears the
-- column. A Sharing table added later is covered without changing this.
create function public.share_delete_user_rows(p_user uuid) returns integer
language plpgsql security definer set search_path = public as $$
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
       and ns.nspname = 'public' and t.relname !~ '^hs_'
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
end $$;
revoke execute on function public.share_delete_user_rows(uuid) from public, anon, authenticated;
grant execute on function public.share_delete_user_rows(uuid) to service_role;
