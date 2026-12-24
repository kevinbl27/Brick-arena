-- Brick Arena – Update 1.24: Arena-Ruhm kommt immer in der Datenbank an
-- Einmal komplett im Supabase SQL Editor ausführen (kann gefahrlos mehrfach laufen).
--
-- Problem bisher: Der Schummel-Schutz hat jeden Anstieg verworfen, wenn in den letzten
-- 45 Sekunden IRGENDETWAS am Eintrag gespeichert wurde (auch ein Namenswechsel).
-- Das Spiel hat davon nichts gemerkt – der Server hing dauerhaft hinterher.
--
-- Neu:
--  * Eigene Uhr nur für Ruhm-Anstiege (tro_at). Namenswechsel o. Ä. bremsen nicht mehr.
--  * Erlaubter Anstieg wächst mit der Zeit: +60 je volle 45 Sekunden seit dem letzten
--    Anstieg, höchstens +600 auf einmal (gleiches Tempo wie vorher, Schummler bleiben gebremst).
--  * Einmaliger Abgleich: Wer schon hinterherhängt, darf beim nächsten Speichern bis zu
--    +1000 aufholen (das Spiel schickt den richtigen Wert ab 1.24 automatisch nach).
--  * Neu angelegte Einträge starten weiterhin höchstens bei 1499.

alter table public.players add column if not exists tro_at timestamptz;

create or replace function public.ba_guard_players() returns trigger
language plpgsql as $$
declare
  secs  double precision;
  allow int;
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  new.trophies := least(greatest(0, coalesce(new.trophies, 0)), 20000);
  if tg_op = 'INSERT' then
    new.trophies := least(new.trophies, 1499);
    new.tro_at := now();
  else
    new.tro_at := old.tro_at;
    if new.trophies > old.trophies then
      if old.tro_at is null then
        allow := 1000;                                   -- einmaliger Abgleich
      else
        secs  := extract(epoch from (now() - old.tro_at));
        allow := least(600, (floor(secs / 45))::int * 60);
      end if;
      new.trophies := least(new.trophies, old.trophies + greatest(allow, 0));
      if new.trophies > old.trophies then new.tro_at := now(); end if;
    end if;
  end if;
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists ba_guard_players on public.players;
create trigger ba_guard_players before insert or update on public.players
  for each row execute function public.ba_guard_players();

-- Kontrolle: so viele Spieler gibt es (alle haben noch den einmaligen Abgleich frei)
select count(*) as spieler, count(*) filter (where tro_at is null) as abgleich_frei from public.players;
