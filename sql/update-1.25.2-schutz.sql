-- Brick Arena – Update 1.25.2: Schutz gegen Ruhm-Sprünge (z. B. über einen bearbeiteten Spielstand)
-- Kann gefahrlos mehrfach ausgeführt werden.
--
-- Problem bisher: Das Spiel schickt seinen Ruhm selbst. Die Datenbank erlaubte
--  * bei einem neuen Konto sofort bis 1499 Ruhm,
--  * nach 7,5 Minuten Pause auf einen Schlag +600,
--  * bei Konten ohne tro_at einmalig +1000,
--  * im Profil beliebige Werte für Höchststand, Siege und Solo-Rekord.
-- Ein bearbeiteter Spielstand (lokal oder über "Spielstand mit E-Mail sichern") konnte das ausnutzen.
-- Neu: Ruhm steigt nur noch so schnell, wie man wirklich spielen kann.

alter table public.players add column if not exists gain_at  timestamptz;
alter table public.players add column if not exists gain_sum int not null default 0;

create or replace function public.ba_guard_players() returns trigger
language plpgsql as $$
declare
  step constant int := 45;    -- höchster Gewinn pro Match (Platz 1 + Serienbonus = 43)
  gap  constant int := 90;    -- Sekunden zwischen zwei Anstiegen (ein Match dauert länger)
  hour constant int := 300;   -- höchstens +300 Ruhm pro Stunde
  allow int;
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  new.trophies := least(greatest(0, coalesce(new.trophies, 0)), 20000);
  if tg_op = 'INSERT' then
    if not exists (select 1 from public.players p where p.user_id = new.user_id) then
      new.trophies := least(new.trophies, step);   -- neue Konten starten unten
      new.tro_at := now(); new.gain_at := now(); new.gain_sum := new.trophies;
    end if;
  else
    new.tro_at := old.tro_at; new.gain_at := old.gain_at; new.gain_sum := old.gain_sum;
    if new.trophies > old.trophies then
      if old.gain_at is null or old.gain_at < now() - interval '1 hour' then
        new.gain_at := now(); new.gain_sum := 0;
      end if;
      if old.tro_at is not null and old.tro_at > now() - make_interval(secs => gap) then
        allow := 0;
      else
        allow := least(step, hour - new.gain_sum);
      end if;
      new.trophies := least(new.trophies, old.trophies + greatest(allow, 0));
      if new.trophies > old.trophies then
        new.tro_at := now();
        new.gain_sum := new.gain_sum + (new.trophies - old.trophies);
      end if;
    end if;
  end if;
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists ba_guard_players on public.players;
create trigger ba_guard_players before insert or update on public.players
  for each row execute function public.ba_guard_players();

-- Den einmaligen +1000-Abgleich von 1.24.2 schließen
update public.players set tro_at = now() where tro_at is null;

-- Profil: Ruhm, Höchststand und Solo-Werte nur so hoch wie in den Ranglisten-Tabellen
create or replace function public.ba_guard_profiles() returns trigger language plpgsql as $$
declare j jsonb; e jsonb; clean jsonb := '[]'::jsonb; pt int; ms int; mr int;
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  if coalesce(current_setting('ba.rename', true), '') <> '1' then
    if tg_op = 'UPDATE' and old.name is not null and old.name <> 'Spieler' then
      new.name := old.name; new.name_at := old.name_at;
    elsif tg_op = 'INSERT' and (exists (select 1 from public.bots where lower(name) = lower(new.name))
          or exists (select 1 from public.profiles where lower(name) = lower(new.name) and user_id <> new.user_id and updated_at > now() - interval '30 days')) then
      new.name := 'Spieler';
    end if;
  end if;
  if new.frame not in ('basic','frost','lava','drache','krone','kosmos','champ','unreal') then new.frame := 'basic'; end if;

  select p.trophies into pt from public.players p where p.user_id = new.user_id;
  select coalesce(max(s.score), 0), coalesce(max(s.round), 0) into ms, mr
    from public.scores s where s.user_id = new.user_id and s.mode = 'solo';
  pt := coalesce(pt, 0);
  new.trophies  := pt;
  new.peak      := least(greatest(coalesce(new.peak, 0), pt), greatest(pt, case when tg_op = 'UPDATE' then old.peak else 0 end));
  new.best_solo := least(greatest(coalesce(new.best_solo, 0), 0), greatest(ms, case when tg_op = 'UPDATE' then old.best_solo else 0 end));
  new.max_round := least(greatest(coalesce(new.max_round, 0), 0), greatest(mr, case when tg_op = 'UPDATE' then old.max_round else 0 end));
  new.games := least(greatest(coalesce(new.games, 0), 0), 1000000);
  new.wins  := least(greatest(coalesce(new.wins, 0), 0), new.games);
  new.swins := least(greatest(coalesce(new.swins, 0), 0), 100000);
  new.xp := least(greatest(coalesce(new.xp, 0), 0), 2000000);
  j := coalesce(new.last5, '[]'::jsonb);
  if jsonb_typeof(j) = 'array' then
    for e in select * from jsonb_array_elements(j) limit 5 loop
      if jsonb_typeof(e) = 'object' then
        clean := clean || jsonb_build_array(jsonb_build_object(
          't', least(greatest(coalesce((e->>'t')::bigint, 0), 0), 99999999999999),
          'p', least(greatest(coalesce((e->>'p')::int, 10), 1), 10),
          'g', least(greatest(coalesce((e->>'g')::int, 0), -60), 80)));
      end if;
    end loop;
  end if;
  new.last5 := clean;
  new.updated_at := now();
  return new;
end $$;

select count(*) as spieler, count(*) filter (where tro_at is null) as ohne_tro_at from public.players;
