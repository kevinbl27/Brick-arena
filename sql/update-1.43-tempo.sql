-- 1.43: Datenbank schneller bei vielen Spielern – auth.uid() nur einmal pro Abfrage statt pro Zeile (gleiche Regeln, nur schneller)
DO $$ declare r record; q text; w text; begin
 for r in select tablename,policyname,qual,with_check from pg_policies where schemaname='public' and (coalesce(qual,'') ~ 'auth\.uid\(\)' or coalesce(with_check,'') ~ 'auth\.uid\(\)') loop
  q := replace(r.qual,'auth.uid()','(select auth.uid())'); w := replace(r.with_check,'auth.uid()','(select auth.uid())');
  if q is not null then execute format('alter policy %I on public.%I using (%s)', r.policyname, r.tablename, q); end if;
  if w is not null then execute format('alter policy %I on public.%I with check (%s)', r.policyname, r.tablename, w); end if;
 end loop; end $$;
create index if not exists ba_inventory_item_idx on public.ba_inventory(item_id);
create index if not exists ba_purchases_user_idx on public.ba_purchases(user_id);

-- 1.43 Sicherheit: Server-Funktionen nur noch für angemeldete Spieler (jedes Spiel meldet sich automatisch an), nie für Fremde ohne Sitzung
DO $$ declare r record; begin
 for r in select p.oid::regprocedure sig from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='public' and p.prosecdef and (p.proname like 'ba\_%' or p.proname='rls_auto_enable') loop
   execute format('revoke execute on function %s from anon, public', r.sig);
 end loop;
 revoke execute on function public.rls_auto_enable() from authenticated;
end $$;
