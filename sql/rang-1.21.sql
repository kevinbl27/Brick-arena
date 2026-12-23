-- Brick Arena – Update 1.21: Weltrangliste für die Rang-Abzeichen (Platz 1–3, Top 10/50/100/250)
-- Einmal komplett im Supabase SQL Editor ausführen ("Run"). Kann gefahrlos mehrfach ausgeführt werden.
-- Echte Spieler und Bots zählen gemeinsam.

create or replace function public.ba_rank(t int) returns int
language sql stable security definer set search_path = public as $$
  select 1 + (select count(*) from players where trophies > t)::int
           + (select count(*) from bots where trophies > t)::int
$$;
grant execute on function public.ba_rank(int) to anon, authenticated;

select public.ba_rank(1500) as "Platz mit 1500 Ruhm";
