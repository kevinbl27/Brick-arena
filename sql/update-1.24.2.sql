-- Brick Arena – Update 1.24.2: WICHTIGER Ruhm-Fix (alle über 1499 hingen fest)
-- Einmal komplett im Supabase SQL Editor ausführen (kann gefahrlos mehrfach laufen).
--
-- Ursache: Das Spiel speichert per "upsert" (einfügen oder aktualisieren). Dabei läuft in der
-- Datenbank zuerst die Prüfung für NEUE Einträge – und die hat den Wert auf höchstens 1499
-- gekürzt, auch wenn der Spieler schon längst einen Eintrag hatte. Deshalb blieb z. B. Morris
-- bei 1499 hängen, obwohl er 1600+ hat.
-- Neu: Die 1499-Grenze gilt nur noch für wirklich neue Spieler.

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
    -- Gibt es den Spieler schon, entscheidet gleich die Prüfung für Änderungen (unten).
    if not exists (select 1 from public.players p where p.user_id = new.user_id) then
      new.trophies := least(new.trophies, 1499);
    end if;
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

-- Einmaliger Abgleich für alle: wer feststeckt, darf beim nächsten Speichern bis zu +1000 aufholen
update public.players set tro_at = null where trophies >= 1400;

select count(*) as spieler, count(*) filter (where tro_at is null) as abgleich_frei from public.players;
