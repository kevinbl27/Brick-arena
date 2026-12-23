-- Brick Arena – Schutz gegen Schummeln (Update 1.08)
-- Einmal komplett im Supabase SQL Editor ausführen. Kann gefahrlos mehrfach ausgeführt werden.
-- Die Datenbank prüft damit selbst, was das Spiel schickt – auch wenn jemand am Spiel herumbastelt.

-- Zeitstempel, damit die Datenbank zu schnelle Einträge erkennt
alter table public.scores   add column if not exists created_at timestamptz not null default now();
alter table public.ghosts   add column if not exists created_at timestamptz not null default now();
alter table public.feedback add column if not exists created_at timestamptz not null default now();
alter table public.feedback add column if not exists user_id uuid default auth.uid();
alter table public.players  add column if not exists updated_at timestamptz not null default now();

-- 1) Arena-Ruhm: höchstens +60 pro Spiel, höchstens ein Anstieg pro 45 Sekunden,
--    ein neuer Eintrag startet höchstens bei 1499 (also nie direkt in der Top 5).
--    Zu hohe Werte werden still auf das Erlaubte gekürzt.
create or replace function public.ba_guard_players() returns trigger
language plpgsql as $$
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  new.trophies := greatest(0, coalesce(new.trophies, 0));
  if tg_op = 'INSERT' then
    new.trophies := least(new.trophies, 1499);
  else
    if new.trophies > old.trophies then
      if old.updated_at > now() - interval '45 seconds' then
        new.trophies := old.trophies;
      else
        new.trophies := least(new.trophies, old.trophies + 60);
      end if;
    end if;
  end if;
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists ba_guard_players on public.players;
create trigger ba_guard_players before insert or update on public.players
  for each row execute function public.ba_guard_players();

-- 2) Solo-Punkte: Punkte müssen zur Runde passen, höchstens ein Eintrag pro 15 Sekunden
create or replace function public.ba_guard_scores() returns trigger
language plpgsql as $$
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  if new.score < 0 or new.round < 0 or new.round > 1000 then
    raise exception 'ungueltiger Wert';
  end if;
  if new.score > 60 * new.round * new.round + 5000 then
    raise exception 'Punkte passen nicht zur Runde';
  end if;
  if exists (select 1 from public.scores s
             where s.user_id = new.user_id and s.created_at > now() - interval '15 seconds') then
    raise exception 'zu schnell';
  end if;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists ba_guard_scores on public.scores;
create trigger ba_guard_scores before insert on public.scores
  for each row execute function public.ba_guard_scores();

-- 3) Ghost-Läufe: realistische Werte, höchstens einer pro 60 Sekunden
create or replace function public.ba_guard_ghosts() returns trigger
language plpgsql as $$
declare mx numeric;
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  if new.tro < 0 or new.tro > 20000 then raise exception 'ungueltiger Ruhm'; end if;
  if jsonb_array_length(to_jsonb(new.curve)) > 200 then raise exception 'zu lang'; end if;
  select max(x::numeric) into mx from jsonb_array_elements_text(to_jsonb(new.curve)) x;
  if coalesce(mx, 0) > 300000 then raise exception 'unrealistisch'; end if;
  if exists (select 1 from public.ghosts g
             where g.user_id = new.user_id and g.created_at > now() - interval '60 seconds') then
    raise exception 'zu schnell';
  end if;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists ba_guard_ghosts on public.ghosts;
create trigger ba_guard_ghosts before insert on public.ghosts
  for each row execute function public.ba_guard_ghosts();

-- 4) Feedback: höchstens eins pro 20 Sekunden, Text begrenzt
create or replace function public.ba_guard_feedback() returns trigger
language plpgsql as $$
begin
  new.text := left(coalesce(new.text, ''), 2000);
  if exists (select 1 from public.feedback f
             where f.user_id = new.user_id and f.created_at > now() - interval '20 seconds') then
    raise exception 'zu schnell';
  end if;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists ba_guard_feedback on public.feedback;
create trigger ba_guard_feedback before insert on public.feedback
  for each row execute function public.ba_guard_feedback();

-- 5) Spielstände: höchstens 300 KB pro Spieler
create or replace function public.ba_guard_saves() returns trigger
language plpgsql as $$
begin
  if pg_column_size(new.data) > 300000 then raise exception 'Spielstand zu gross'; end if;
  return new;
end $$;
drop trigger if exists ba_guard_saves on public.saves;
create trigger ba_guard_saves before insert or update on public.saves
  for each row execute function public.ba_guard_saves();

-- Kontrolle: Zeigt, ob überall die Zeilen-Sicherheit (RLS) an ist. Alle 5 sollten "true" haben.
select relname as tabelle, relrowsecurity as rls_an
from pg_class where relname in ('saves','scores','players','ghosts','feedback') order by 1;
