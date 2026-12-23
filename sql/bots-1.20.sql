-- Brick Arena – Update 1.20: Bots mit Lernkurve + öffentliche Profile
-- Einmal komplett im Supabase SQL Editor ausführen ("Run"). Kann gefahrlos mehrfach ausgeführt werden.
-- Danach spielen die Bots rund um die Uhr selbst Arena-Spiele (alle 15 Minuten ein Schritt).

-- ========== 1) Öffentliche Spielerprofile (nur Anzeige-Daten, nichts Privates) ==========
create table if not exists public.profiles (
  user_id    uuid primary key default auth.uid(),
  name       text not null default 'Spieler',
  frame      text not null default 'basic',
  trophies   int  not null default 0,
  peak       int  not null default 0,
  swins      int  not null default 0,
  wins       int  not null default 0,
  games      int  not null default 0,
  best_solo  int  not null default 0,
  max_round  int  not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
drop policy if exists "profiles lesen" on public.profiles;
create policy "profiles lesen" on public.profiles for select using (true);
drop policy if exists "profiles eigenes schreiben" on public.profiles;
create policy "profiles eigenes schreiben" on public.profiles for insert with check (user_id = auth.uid());
drop policy if exists "profiles eigenes aendern" on public.profiles;
create policy "profiles eigenes aendern" on public.profiles for update using (user_id = auth.uid()) with check (user_id = auth.uid());

create or replace function public.ba_guard_profiles() returns trigger language plpgsql as $$
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  if new.frame not in ('basic','frost','lava','drache','krone','kosmos','champ') then new.frame := 'basic'; end if;
  new.trophies := least(greatest(new.trophies, 0), 20000);
  new.peak := least(greatest(new.peak, new.trophies), 20000);
  new.swins := least(greatest(new.swins, 0), 100000);
  new.wins := least(greatest(new.wins, 0), 100000);
  new.games := least(greatest(new.games, 0), 1000000);
  new.best_solo := least(greatest(new.best_solo, 0), 100000000);
  new.max_round := least(greatest(new.max_round, 0), 1000);
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists ba_guard_profiles on public.profiles;
create trigger ba_guard_profiles before insert or update on public.profiles for each row execute function public.ba_guard_profiles();

-- ========== 2) Bot-Stamm ==========
create table if not exists public.bots (
  id         serial primary key,
  name       text not null unique,
  frame      text not null default 'basic',
  talent     real not null,          -- persönliche Grenze (wie stark er höchstens wird)
  skill      real not null,          -- aktuelle Stärke, wächst mit jedem Spiel
  activity   real not null,          -- wie viele Spiele pro Tag ungefähr
  tz         int  not null default 0,-- verschobener Tagesrhythmus (Schlafenszeit)
  trophies   int  not null default 0,
  peak       int  not null default 0,
  swins      int  not null default 0,
  wins       int  not null default 0,
  games      int  not null default 0,
  streak     int  not null default 0,
  best_solo  int  not null default 0,
  max_round  int  not null default 0,
  season     int  not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.bots enable row level security;
drop policy if exists "bots lesen" on public.bots;
create policy "bots lesen" on public.bots for select using (true);
-- (kein Schreibrecht für Spieler – nur die Funktion unten ändert Bots)

create table if not exists public.ba_state (k text primary key, v timestamptz not null default now());
alter table public.ba_state enable row level security;

-- Saison wie im Spiel: Start 20.12.2026 23:00 UTC, 28 Tage
create or replace function public.ba_season_no() returns int language sql immutable as $$
  select greatest(1, floor(extract(epoch from (now() - timestamptz '2026-12-20 23:00+00')) / (28*86400))::int + 1)
$$;

-- Bots einmalig anlegen (180 Stück, erfundene Namen)
do $$
declare
  a text[] := array['Turbo','Pixel','Neon','Mega','Ultra','Hyper','Laser','Shadow','Cosmic','Iron','Frost','Blitz','Lucky','Silent','Golden','Wild','Rapid','Brick','Nova','Storm','Crazy','Tiny','Big','Super','Night','Fire','Ice','Rocket'];
  b text[] := array['Fuchs','Wolf','Panda','Hero','Kicker','Joker','Ninja','Falke','Tiger','Hai','Bear','Fox','Owl','King','Boss','Shot','Ball','Brick','Pilot','Racer','Hawk','Star','Knight','Hunter','Rider','Ace'];
  f text[] := array['Lena','Tim','Mia','Ben','Emma','Noah','Lea','Finn','Luna','Paul','Hanna','Elias','Mila','Jonas','Sophie','Leon','Clara','Felix','Ida','Theo','Nele','Max','Zoe','Ole','Lotta','Milo','Greta','Anton','Yara','Kai'];
  n int; nm text; i int := 0; t real; r real;
begin
  if (select count(*) from public.bots) >= 150 then return; end if;
  while (select count(*) from public.bots) < 180 and i < 5000 loop
    i := i + 1; r := random();
    if r < 0.45 then nm := a[1+floor(random()*array_length(a,1))] || b[1+floor(random()*array_length(b,1))] || case when random()<0.5 then (10+floor(random()*89))::text else '' end;
    elsif r < 0.8 then nm := f[1+floor(random()*array_length(f,1))] || case when random()<0.6 then (10+floor(random()*89))::text when random()<0.5 then '_' || lower(b[1+floor(random()*array_length(b,1))]) else '' end;
    else nm := lower(b[1+floor(random()*array_length(b,1))]) || '_' || (10+floor(random()*89))::text; end if;
    -- Talent: die meisten mittel, wenige richtig stark (Spitzen-Bots können oben mithalten)
    t := 0.55 + 1.75 * power(random(), 2.2);
    insert into public.bots(name, talent, skill, activity, tz, trophies, peak, season)
      values (left(nm,16), t, 0.5 + random()*0.15, 4 + random()*26, floor(random()*6)::int - 2,
              floor(random()*120)::int, 0, public.ba_season_no())
      on conflict (name) do nothing;
  end loop;
  update public.bots set peak = trophies where peak < trophies;
end $$;

-- Gegnerstärke wie im Spiel (botDF) und Ruhm-Tabelle wie im Spiel (TGL / Serienbonus)
create or replace function public.ba_df(t int) returns real language sql immutable as $$
  select (0.55 + 1.17 * power(least(1.0, t/1500.0), 1.25) + case when t > 1500 then 0.6 * least(1.0, (t-1500)/1500.0) else 0 end)::real
$$;
create or replace function public.ba_tier(t int) returns int language sql immutable as $$
  select case when t >= 1500 then 4 when t >= 900 then 3 when t >= 500 then 2 when t >= 200 then 1 else 0 end
$$;
create or replace function public.ba_gain(t int, place int) returns int language sql immutable as $$
  select (array[
    array[28,20,14,9,5,2,0,-2,-4,-6],
    array[24,17,11,6,2,-1,-3,-5,-7,-9],
    array[20,14,9,4,1,-2,-5,-8,-10,-12],
    array[16,11,7,2,-2,-6,-9,-12,-15,-18],
    array[14,9,5,1,-4,-8,-12,-15,-18,-20]])[public.ba_tier(t)+1][least(10, greatest(1, place))]
$$;

-- Ein Schritt: jeder Bot spielt je nach Aktivität und Tageszeit ein paar Matches.
-- ba_bot_run ist intern (Spieler können sie nicht aufrufen), ba_bot_tick darf jeder anstoßen –
-- sie läuft aber höchstens alle 10 Minuten wirklich.
create or replace function public.ba_bot_run(hrs real, hour_now int) returns int
language plpgsql security definer set search_path = public as $$
declare
  r record; g int; gi int; place int; rel real; opp real; noise real;
  top_real int; cap real; brake real; learn real; gain int; sn int; played int := 0; hour int; fr text; w real;
begin
  sn := ba_season_no();
  -- Lernen von den Besten: stärkster echter Spieler als Messlatte (mindestens 1500)
  select greatest(1500, coalesce(max(trophies), 0)) into top_real from players;
  cap := ba_df(top_real) * 1.12;

  for r in select * from bots loop
    -- Saisonwechsel: eine Liga tiefer, Saison-Siege auf 0
    if r.season < sn then
      r.trophies := (array[0,0,200,500,900])[ba_tier(r.trophies)+1];
      r.swins := 0; r.season := sn; r.streak := 0;
    end if;
    hour := (hour_now + r.tz + 24) % 24;
    -- nachts (1–8 Uhr) kaum aktiv, abends am meisten
    w := case when hour between 1 and 8 then 0.05 when hour between 17 and 23 then 1.6 else 0.8 end;
    g := floor(r.activity / 24.0 * hrs * w * (0.4 + random()*1.2))::int;
    if random() < (r.activity / 24.0 * hrs * w) - g then g := g + 1; end if;
    g := least(g, 12);
    for gi in 1..g loop
      -- Gegner etwa so stark wie die eigene Liga; der Bot ist so gut wie seine aktuelle Stärke
      opp := ba_df(r.trophies);
      noise := (random() + random() + random() - 1.5) * 0.35;
      -- Bremse: Bots spielen höchstens so stark wie der beste echte Spieler (+ ein bisschen) – sie halten mit, laufen aber nicht davon
      rel := least(r.skill, cap) / opp + noise;
      place := greatest(1, least(10, round(5.5 - (rel - 1.0) * 9.0 + (random()-0.5) * 3.0)::int));
      gain := ba_gain(r.trophies, place);
      if place = 1 then
        r.streak := r.streak + 1; r.wins := r.wins + 1; r.swins := r.swins + 1;
        if r.streak >= 2 then gain := gain + (array[array[5,10,15],array[4,8,12],array[3,6,9],array[2,4,6],array[2,4,6]])[ba_tier(r.trophies)+1][least(3, r.streak-1)]; end if;
      else r.streak := 0; end if;
      r.trophies := greatest(0, r.trophies + gain);
      r.peak := greatest(r.peak, r.trophies);
      r.games := r.games + 1;
      -- Lernkurve: am Anfang schnell, später langsam, bis zum persönlichen Talent.
      -- Bremse: ist ein Bot schon über dem besten echten Spieler, lernt er kaum noch.
      brake := case when r.trophies > top_real + 60 then 0.15 when r.trophies > top_real - 100 then 0.6 else 1.0 end;
      learn := 0.004 + 0.02 / (1 + r.games / 40.0);
      r.skill := least(r.talent, r.skill + (r.talent - r.skill) * learn * brake);
      played := played + 1;
    end loop;
    -- Solo-Werte wachsen langsam mit dem Talent (für das Profil)
    r.max_round := greatest(r.max_round, floor(18 + r.talent * 30 * least(1.0, r.games / 300.0) + random()*6)::int);
    r.best_solo := greatest(r.best_solo, floor(r.max_round * r.max_round * (2.5 + random()))::int);
    -- Rahmen wie im Spiel (BFW je Liga): die meisten Basic, seltene Rahmen erst weiter oben.
    -- Jeder Bot hat eine feste Glückszahl, so behält er seinen Rahmen und bekommt beim Aufstieg evtl. einen besseren.
    w := ((r.id * 7919 + 104729) % 1000) / 1000.0;
    fr := case ba_tier(r.peak)
      when 0 then case when w < .94 then 'basic' when w < .98 then 'frost' else 'lava' end
      when 1 then case when w < .87 then 'basic' when w < .94 then 'frost' when w < .99 then 'lava' else 'drache' end
      when 2 then case when w < .75 then 'basic' when w < .86 then 'frost' when w < .95 then 'lava' when w < .985 then 'drache' when w < .995 then 'krone' else 'kosmos' end
      when 3 then case when w < .58 then 'basic' when w < .73 then 'frost' when w < .86 then 'lava' when w < .94 then 'drache' when w < .97 then 'krone' when w < .995 then 'kosmos' else 'champ' end
      else case when w < .42 then 'basic' when w < .57 then 'frost' when w < .71 then 'lava' when w < .83 then 'drache' when w < .90 then 'krone' when w < .96 then 'kosmos' else 'champ' end end;
    -- Champion-Rahmen nur, wer wirklich Meister war
    if fr = 'champ' and r.peak < 1500 then fr := 'kosmos'; end if;
    r.frame := fr;
    update bots set trophies=r.trophies, peak=r.peak, swins=r.swins, wins=r.wins, games=r.games, streak=r.streak,
      skill=r.skill, season=r.season, frame=r.frame, max_round=r.max_round, best_solo=r.best_solo, updated_at=now()
      where id = r.id;
  end loop;
  return played;
end $$;
revoke all on function public.ba_bot_run(real, int) from public, anon, authenticated;

create or replace function public.ba_bot_tick() returns int
language plpgsql security definer set search_path = public as $$
declare last timestamptz; hrs real;
begin
  select v into last from ba_state where ba_state.k = 'bot_tick';
  if last is not null and last > now() - interval '10 minutes' then return 0; end if;
  insert into ba_state(k, v) values ('bot_tick', now()) on conflict (k) do update set v = now();
  hrs := least(12, greatest(0.25, extract(epoch from (now() - coalesce(last, now() - interval '1 hour'))) / 3600.0));
  return ba_bot_run(hrs, extract(hour from now() at time zone 'Europe/Berlin')::int);
end $$;
grant execute on function public.ba_bot_tick() to anon, authenticated;

-- Zeitplan: alle 15 Minuten (falls pg_cron verfügbar ist). Ohne pg_cron stößt das Spiel den Schritt selbst an.
do $$
begin
  begin
    create extension if not exists pg_cron;
  exception when others then raise notice 'pg_cron nicht verfügbar – das Spiel stößt die Bots selbst an';
  end;
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'ba-bots';
    perform cron.schedule('ba-bots', '*/15 * * * *', 'select public.ba_bot_tick()');
  end if;
end $$;

-- Ersten Schritt sofort ausführen, damit die Bots loslegen
select public.ba_bot_tick();
