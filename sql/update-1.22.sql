-- Brick Arena – Update 1.22: Namen, Rang wie Top-10-Liste, Bots 2.0
-- Einmal komplett im Supabase SQL Editor ausführen ("Run"). Kann gefahrlos mehrfach ausgeführt werden.

-- ========== 1) Rang genau wie die Top-10-Liste (jeder Name nur einmal) ==========
create or replace function public.ba_rank2(t int, nm text) returns int
language sql stable security definer set search_path = public as $$
  select 1 + count(distinct lower(n))::int from (
    select name n from players where trophies > t
    union all
    select name from bots where trophies > t
  ) x where lower(n) <> lower(coalesce(nm, ''))
$$;
grant execute on function public.ba_rank2(int, text) to anon, authenticated;

-- ========== 2) Namen: ein Spieler = ein Eintrag, 1x pro Tag ändern, jeder Name nur einmal ==========
alter table public.profiles add column if not exists name_at timestamptz;

-- Name im Profil darf nur noch über ba_rename geändert werden (nicht mehr nebenbei beim Speichern)
create or replace function public.ba_guard_profiles() returns trigger language plpgsql as $$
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

-- Antwort: 'ok' | 'taken' | 'wait:<Sekunden>' | 'bad'
create or replace function public.ba_rename(nm text) returns text
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); n text; last timestamptz; cur text; first boolean; same boolean;
begin
  if uid is null then return 'bad'; end if;
  n := left(btrim(regexp_replace(coalesce(nm, ''), '\s+', ' ', 'g')), 16);
  if length(n) < 1 or lower(n) = 'spieler' then return 'bad'; end if;
  select name, name_at into cur, last from profiles where user_id = uid;
  first := cur is null or cur = 'Spieler';
  same := not first and lower(cur) = lower(n);
  if not first and cur = n then return 'ok'; end if;
  -- vergeben: Bots oder ein anderer Spieler, der in den letzten 30 Tagen aktiv war
  if not same and (exists (select 1 from bots where lower(name) = lower(n))
     or exists (select 1 from profiles where lower(name) = lower(n) and user_id <> uid and updated_at > now() - interval '30 days')) then
    return 'taken';
  end if;
  -- 1x pro Tag (der allererste Name und reine Groß-/Kleinschreibung zählen nicht)
  if not first and not same and last is not null and last > now() - interval '24 hours' then
    return 'wait:' || ceil(extract(epoch from (last + interval '24 hours' - now())))::int;
  end if;
  perform set_config('ba.rename', '1', true);
  insert into profiles(user_id, name, name_at) values (uid, n, null)
    on conflict (user_id) do update set name = excluded.name,
      name_at = case when first or same then profiles.name_at else now() end;
  -- alle Einträge des Spielers auf den neuen Namen umstellen
  update players set name = n where user_id = uid;
  update scores  set name = n where user_id = uid;
  update ghosts  set name = n where user_id = uid;
  return 'ok';
end $$;
grant execute on function public.ba_rename(text) to authenticated;

-- ========== 3) Bots 2.0 ==========
alter table public.bots add column if not exists last_active timestamptz not null default now();
alter table public.bots add column if not exists pause_until timestamptz;
alter table public.bots add column if not exists ext_hour timestamptz;
alter table public.bots add column if not exists ext_n int not null default 0;

create table if not exists public.ba_reports (user_id uuid primary key, at timestamptz not null default now(), n int not null default 0);
alter table public.ba_reports enable row level security;

-- Matches gegen echte Spieler zählen für die Bots.
-- ids = Bot-Nummern aus der Lobby, places = ihr Platz (1–10).
-- Schutz: höchstens 1 Meldung pro 60 s pro Spieler, höchstens 9 Bots, jeder Bot höchstens 6 fremde Matches pro Stunde,
-- und nur Bots, deren Ruhm zum Ruhm des Spielers passt (± 450).
create or replace function public.ba_match_report(ids int[], places int[]) returns int
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); my int; k int; r record; pl int; gain int; done int := 0; seen int[] := '{}';
begin
  if uid is null or ids is null or places is null then return 0; end if;
  if array_length(ids, 1) is null or array_length(ids, 1) <> array_length(places, 1) or array_length(ids, 1) > 9 then return 0; end if;
  if exists (select 1 from ba_reports where user_id = uid and at > now() - interval '60 seconds') then return 0; end if;
  insert into ba_reports(user_id, at, n) values (uid, now(), 1) on conflict (user_id) do update set at = now(), n = ba_reports.n + 1;
  select coalesce(max(trophies), 0) into my from players where user_id = uid;
  for k in 1..array_length(ids, 1) loop
    pl := places[k];
    if pl is null or pl < 1 or pl > 10 or ids[k] = any(seen) then continue; end if;
    seen := seen || ids[k];
    select * into r from bots where id = ids[k] for update;
    if not found then continue; end if;
    if abs(r.trophies - my) > 450 then continue; end if;
    if r.ext_hour is null or r.ext_hour < now() - interval '1 hour' then r.ext_hour := now(); r.ext_n := 0; end if;
    if r.ext_n >= 6 then continue; end if;
    gain := ba_gain(r.trophies, pl);
    if pl = 1 then
      r.streak := r.streak + 1; r.wins := r.wins + 1; r.swins := r.swins + 1;
      if r.streak >= 2 then gain := gain + (array[array[5,10,15],array[4,8,12],array[3,6,9],array[2,4,6],array[2,4,6]])[ba_tier(r.trophies)+1][least(3, r.streak-1)]; end if;
    else r.streak := 0; end if;
    update bots set trophies = greatest(0, r.trophies + gain), peak = greatest(r.peak, r.trophies + gain),
      wins = r.wins, swins = r.swins, streak = r.streak, games = r.games + 1,
      skill = least(r.talent, r.skill + (r.talent - r.skill) * (0.004 + 0.02 / (1 + r.games / 40.0))),
      ext_hour = r.ext_hour, ext_n = r.ext_n + 1, last_active = now(), pause_until = null
      where id = r.id;
    done := done + 1;
  end loop;
  return done;
end $$;
grant execute on function public.ba_match_report(int[], int[]) to authenticated;

-- Bot-Schritt neu: Pausen (manche Bots spielen ein paar Tage nicht) und „zuletzt aktiv“
create or replace function public.ba_bot_run(hrs real, hour_now int) returns int
language plpgsql security definer set search_path = public as $$
declare
  r record; g int; gi int; place int; rel real; opp real; noise real;
  top_real int; cap real; brake real; learn real; gain int; sn int; played int := 0; hour int; fr text; w real;
begin
  sn := ba_season_no();
  select greatest(1500, coalesce(max(trophies), 0)) into top_real from players;
  cap := ba_df(top_real) * 1.12;

  for r in select * from bots loop
    if r.season < sn then
      r.trophies := (array[0,0,200,500,900])[ba_tier(r.trophies)+1];
      r.swins := 0; r.season := sn; r.streak := 0;
    end if;
    -- Pause: ca. 1x im Monat macht ein Bot 1–4 Tage Pause
    if r.pause_until is null and random() < 0.0015 * hrs then
      r.pause_until := now() + (1 + floor(random() * 4)) * interval '1 day';
    end if;
    if r.pause_until is not null and r.pause_until < now() then r.pause_until := null; end if;
    hour := (hour_now + r.tz + 24) % 24;
    w := case when hour between 1 and 8 then 0.05 when hour between 17 and 23 then 1.6 else 0.8 end;
    if r.pause_until is not null then w := 0; end if;
    g := floor(r.activity / 24.0 * hrs * w * (0.4 + random()*1.2))::int;
    if random() < (r.activity / 24.0 * hrs * w) - g then g := g + 1; end if;
    g := least(g, 12);
    for gi in 1..g loop
      opp := ba_df(r.trophies);
      noise := (random() + random() + random() - 1.5) * 0.35;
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
      brake := case when r.trophies > top_real + 60 then 0.15 when r.trophies > top_real - 100 then 0.6 else 1.0 end;
      learn := 0.004 + 0.02 / (1 + r.games / 40.0);
      r.skill := least(r.talent, r.skill + (r.talent - r.skill) * learn * brake);
      played := played + 1;
    end loop;
    if g > 0 then
      r.last_active := now() - (random() * least(hrs, 1)) * interval '1 hour';
      r.max_round := greatest(r.max_round, floor(18 + r.talent * 30 * least(1.0, r.games / 300.0) + random()*6)::int);
      r.best_solo := greatest(r.best_solo, floor(r.max_round * r.max_round * (2.5 + random()))::int);
    end if;
    w := ((r.id * 7919 + 104729) % 1000) / 1000.0;
    fr := case ba_tier(r.peak)
      when 0 then case when w < .94 then 'basic' when w < .98 then 'frost' else 'lava' end
      when 1 then case when w < .87 then 'basic' when w < .94 then 'frost' when w < .99 then 'lava' else 'drache' end
      when 2 then case when w < .75 then 'basic' when w < .86 then 'frost' when w < .95 then 'lava' when w < .985 then 'drache' when w < .995 then 'krone' else 'kosmos' end
      when 3 then case when w < .58 then 'basic' when w < .73 then 'frost' when w < .86 then 'lava' when w < .94 then 'drache' when w < .97 then 'krone' when w < .995 then 'kosmos' else 'champ' end
      else case when w < .42 then 'basic' when w < .57 then 'frost' when w < .71 then 'lava' when w < .83 then 'drache' when w < .90 then 'krone' when w < .96 then 'kosmos' else 'champ' end end;
    if fr = 'champ' and r.peak < 1500 then fr := 'kosmos'; end if;
    update bots set trophies=r.trophies, peak=r.peak, swins=r.swins, wins=r.wins, games=r.games, streak=r.streak,
      skill=r.skill, season=r.season, frame=fr, max_round=r.max_round, best_solo=r.best_solo,
      pause_until=r.pause_until, last_active=r.last_active, updated_at=now()
      where id = r.id;
  end loop;
  return played;
end $$;
revoke all on function public.ba_bot_run(real, int) from public, anon, authenticated;

-- Realistischere Bot-Namen (einmalig; nur Bots, die noch einen alten Namen haben)
do $$
declare
  vn text[] := array['Lena','Tim','Mia','Ben','Emma','Noah','Lea','Finn','Luna','Paul','Hanna','Elias','Mila','Jonas','Sophie','Leon','Clara','Felix','Ida','Theo','Nele','Max','Zoe','Ole','Lotta','Milo','Greta','Anton','Yara','Kai','Moritz','Jule','Luis','Emily','Niklas','Sarah','Tobi','Lukas','Marie','Jannik','Laura','Fabi','Sven','Nico','Aylin','Deniz','Can','Elif','Mats','Pia','Robin','Chris','Dennis','Julia','Vanessa','Kevin','Marcel','Lisa','Jan','Dominik'];
  wd text[] := array['Gamer','Pro','HD','TV','Live','Zocker','Brick','Arena','Shot','Ace','King','Queen','Boss','Fox','Wolf','Ninja','Hunter','Blitz','Rocket','Panda'];
  r record; nm text; t int; j int;
begin
  if exists (select 1 from ba_state where ba_state.k = 'names_122') then return; end if;
  for r in select id from bots order by id loop
    for j in 1..20 loop
      t := floor(random()*9)::int;
      nm := case t
        when 0 then vn[1+floor(random()*60)] || (floor(random()*90)+10)::text
        when 1 then lower(vn[1+floor(random()*60)]) || '.' || lower(left(vn[1+floor(random()*60)],1))
        when 2 then vn[1+floor(random()*60)] || wd[1+floor(random()*20)]
        when 3 then 'xX' || vn[1+floor(random()*60)] || 'Xx'
        when 4 then lower(vn[1+floor(random()*60)]) || '_' || (2000+floor(random()*12))::text
        when 5 then 'ttv_' || lower(vn[1+floor(random()*60)])
        when 6 then vn[1+floor(random()*60)]
        when 7 then 'Der' || vn[1+floor(random()*60)]
        else lower(wd[1+floor(random()*20)]) || lower(vn[1+floor(random()*60)]) end;
      nm := left(nm, 16);
      if not exists (select 1 from bots where lower(name) = lower(nm))
         and not exists (select 1 from players where lower(name) = lower(nm))
         and not exists (select 1 from profiles where lower(name) = lower(nm)) then
        update bots set name = nm where id = r.id; exit;
      end if;
    end loop;
  end loop;
  insert into ba_state(k, v) values ('names_122', now()) on conflict (k) do nothing;
end $$;

select count(*) as "Bots", max(trophies) as "Höchster Bot-Ruhm" from public.bots;
