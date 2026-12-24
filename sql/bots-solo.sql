-- Brick Arena – Bots spielen auch Solo (aber eher schwach)
-- Einmal im Supabase SQL Editor ausführen (kann gefahrlos mehrfach laufen).
-- Bots haben schon Solo-Werte; neu werden sie gedeckelt: höchstens Runde 75 und
-- höchstens 60 % vom besten echten Solo-Rekord – echte gute Spieler bleiben vorne.

create or replace function public.ba_guard_bots_solo() returns trigger language plpgsql as $$
declare top_real int;
begin
  select coalesce(max(score), 20000) into top_real from public.scores where mode = 'solo';
  new.max_round := least(greatest(new.max_round, 0), 75);
  new.best_solo := least(greatest(new.best_solo, 0),
                         floor(new.max_round * new.max_round * 1.6)::int,
                         floor(greatest(top_real, 20000) * 0.6)::int);
  return new;
end $$;
drop trigger if exists ba_guard_bots_solo on public.bots;
create trigger ba_guard_bots_solo before insert or update on public.bots
  for each row execute function public.ba_guard_bots_solo();

-- vorhandene Werte einmal anpassen
update public.bots set best_solo = best_solo;

select count(*) filter (where best_solo > 0) as "Bots mit Solo-Wert", max(best_solo) as "bester Bot", round(avg(best_solo) filter (where best_solo > 0)) as "Schnitt",
       (select max(score) from public.scores where mode = 'solo') as "bester echter Spieler" from public.bots;
