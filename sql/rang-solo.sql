-- Brick Arena – eigener Platz in der Solo-Rangliste (für die Zeile unter der Top 10)
-- Einmal im Supabase SQL Editor ausführen.
create or replace function public.ba_rank_solo(s int, nm text) returns int
language sql stable security definer set search_path = public as $$
  select 1 + count(distinct lower(n))::int from (
    select name n from scores where mode = 'solo' and score > s
    union all
    select name from bots where best_solo > s
  ) x where lower(n) <> lower(coalesce(nm, ''))
$$;
grant execute on function public.ba_rank_solo(int, text) to anon, authenticated;

select public.ba_rank_solo(10000, '') as "Platz bei 10.000 Punkten";
