-- Brick Arena – Update 1.23: Liga Unreal (ab 2000 Ruhm), Level/XP, letzte 5 Matches, Freunde und Postfach
-- Einmal komplett im Supabase SQL Editor ausführen ("Run"). Kann gefahrlos mehrfach ausgeführt werden.

-- ========== 1) Neue Spalten ==========
alter table public.profiles add column if not exists xp int not null default 0;
alter table public.profiles add column if not exists last5 jsonb not null default '[]'::jsonb;
alter table public.bots add column if not exists last5 jsonb not null default '[]'::jsonb;

-- Profil-Schutz erweitern: XP begrenzen, letzte 5 Matches nur in der richtigen Form
create or replace function public.ba_guard_profiles() returns trigger language plpgsql as $$
declare j jsonb; e jsonb; clean jsonb := '[]'::jsonb;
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
  new.trophies := least(greatest(new.trophies, 0), 20000);
  new.peak := least(greatest(new.peak, new.trophies), 20000);
  new.swins := least(greatest(new.swins, 0), 100000);
  new.wins := least(greatest(new.wins, 0), 100000);
  new.games := least(greatest(new.games, 0), 1000000);
  new.best_solo := least(greatest(new.best_solo, 0), 100000000);
  new.max_round := least(greatest(new.max_round, 0), 1000);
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

-- ========== 2) Liga Unreal ab 2000 Ruhm (gilt auch für die Bots) ==========
create or replace function public.ba_tier(t int) returns int language sql immutable as $$
  select case when t >= 2000 then 5 when t >= 1500 then 4 when t >= 900 then 3 when t >= 500 then 2 when t >= 200 then 1 else 0 end
$$;
create or replace function public.ba_gain(t int, place int) returns int language sql immutable as $$
  select (array[
    array[28,20,14,9,5,2,0,-2,-4,-6],
    array[24,17,11,6,2,-1,-3,-5,-7,-9],
    array[20,14,9,4,1,-2,-5,-8,-10,-12],
    array[16,11,7,2,-2,-6,-9,-12,-15,-18],
    array[14,9,5,1,-4,-8,-12,-15,-18,-20],
    array[12,8,4,0,-5,-9,-13,-16,-19,-22]])[public.ba_tier(t)+1][least(10, greatest(1, place))]
$$;
create or replace function public.ba_streak(t int, s int) returns int language sql immutable as $$
  select (array[array[5,10,15],array[4,8,12],array[3,6,9],array[2,4,6],array[2,4,6],array[2,4,6]])[public.ba_tier(t)+1][least(3, greatest(1, s-1))]
$$;

-- Letztes Match an die Liste der letzten 5 eines Bots hängen
create or replace function public.ba_last5_add(j jsonb, place int, gain int) returns jsonb language sql immutable as $$
  select coalesce((select jsonb_agg(x) from (select x from jsonb_array_elements(
    jsonb_build_array(jsonb_build_object('t', floor(extract(epoch from now()) * 1000)::bigint, 'p', place, 'g', gain)) || coalesce(j, '[]'::jsonb)
  ) with ordinality as a(x, i) order by i limit 5) s), '[]'::jsonb)
$$;

-- Bot-Schritt (wie 1.22, plus Unreal, letzte 5 Matches und Freundschaftsanfragen an Bots)
create or replace function public.ba_bot_run(hrs real, hour_now int) returns int
language plpgsql security definer set search_path = public as $$
declare
  r record; g int; gi int; place int; rel real; opp real; noise real;
  top_real int; cap real; brake real; learn real; gain int; sn int; played int := 0; hour int; fr text; w real; l5 jsonb;
begin
  sn := ba_season_no();
  select greatest(1500, coalesce(max(trophies), 0)) into top_real from players;
  cap := ba_df(top_real) * 1.12;

  for r in select * from bots loop
    l5 := r.last5;
    if r.season < sn then
      r.trophies := (array[0,0,200,500,900,1500])[ba_tier(r.trophies)+1];
      r.swins := 0; r.season := sn; r.streak := 0;
    end if;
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
        if r.streak >= 2 then gain := gain + ba_streak(r.trophies, r.streak); end if;
      else r.streak := 0; end if;
      gain := greatest(-r.trophies, gain);
      r.trophies := r.trophies + gain;
      r.peak := greatest(r.peak, r.trophies);
      r.games := r.games + 1;
      l5 := ba_last5_add(l5, place, gain);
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
      when 4 then case when w < .42 then 'basic' when w < .57 then 'frost' when w < .71 then 'lava' when w < .83 then 'drache' when w < .90 then 'krone' when w < .96 then 'kosmos' else 'champ' end
      else case when w < .25 then 'basic' when w < .38 then 'lava' when w < .52 then 'drache' when w < .64 then 'krone' when w < .76 then 'kosmos' when w < .88 then 'champ' else 'unreal' end end;
    if fr = 'champ' and r.peak < 1500 then fr := 'kosmos'; end if;
    if fr = 'unreal' and r.peak < 2000 then fr := 'champ'; end if;
    update bots set trophies=r.trophies, peak=r.peak, swins=r.swins, wins=r.wins, games=r.games, streak=r.streak,
      skill=r.skill, season=r.season, frame=fr, max_round=r.max_round, best_solo=r.best_solo,
      pause_until=r.pause_until, last_active=r.last_active, last5=l5, updated_at=now()
      where id = r.id;
  end loop;

  -- Bots beantworten Freundschaftsanfragen nach und nach (aktive Bots schneller), manche nie
  update public.ba_friends f set status = 'ok', answered_at = now()
    from bots b
    where f.bot = b.id and f.status = 'pending' and b.pause_until is null
      and f.created_at < now() - interval '20 minutes'
      and random() < least(0.9, 0.25 * hrs * (b.activity / 15.0))
      and ((b.id * 31 + 7) % 10) < 8;
  return played;
end $$;
revoke all on function public.ba_bot_run(real, int) from public, anon, authenticated;

-- Matches echter Spieler gegen Bots (wie 1.22, plus Unreal und letzte 5)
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
      if r.streak >= 2 then gain := gain + ba_streak(r.trophies, r.streak); end if;
    else r.streak := 0; end if;
    gain := greatest(-r.trophies, gain);
    update bots set trophies = r.trophies + gain, peak = greatest(r.peak, r.trophies + gain),
      wins = r.wins, swins = r.swins, streak = r.streak, games = r.games + 1,
      skill = least(r.talent, r.skill + (r.talent - r.skill) * (0.004 + 0.02 / (1 + r.games / 40.0))),
      ext_hour = r.ext_hour, ext_n = r.ext_n + 1, last_active = now(), pause_until = null,
      last5 = ba_last5_add(r.last5, pl, gain)
      where id = r.id;
    done := done + 1;
  end loop;
  return done;
end $$;
grant execute on function public.ba_match_report(int[], int[]) to authenticated;

-- ========== 3) Freunde und Postfach (ohne Chat) ==========
create table if not exists public.ba_friends (
  id bigserial primary key,
  a uuid not null,                 -- wer die Anfrage geschickt hat
  b uuid,                          -- echter Spieler, der sie bekommt
  bot int,                         -- oder ein Bot
  status text not null default 'pending',   -- 'pending' | 'ok'
  seen_a boolean not null default false,    -- Absender hat „angenommen“ schon gesehen
  created_at timestamptz not null default now(),
  answered_at timestamptz
);
create unique index if not exists ba_friends_ab on public.ba_friends (a, b) where b is not null;
create unique index if not exists ba_friends_abot on public.ba_friends (a, bot) where bot is not null;
alter table public.ba_friends enable row level security;
-- Kein direkter Zugriff – alles läuft über die Funktionen unten

-- Anfrage schicken: an einen Spieler (user_id) oder einen Bot ('bot:<nr>')
-- Antwort: 'ok' | 'sent' | 'already' | 'limit' | 'self' | 'unknown'
create or replace function public.ba_friend_add(target text) returns text
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); tu uuid; tb int; n int;
begin
  if uid is null or target is null then return 'unknown'; end if;
  select count(*) into n from ba_friends where a = uid and created_at > now() - interval '24 hours';
  if n >= 25 then return 'limit'; end if;
  select count(*) into n from ba_friends where (a = uid or b = uid) and status = 'ok';
  if n >= 100 then return 'limit'; end if;
  if target like 'bot:%' then
    tb := nullif(substr(target, 5), '')::int;
    if not exists (select 1 from bots where id = tb) then return 'unknown'; end if;
    if exists (select 1 from ba_friends where a = uid and bot = tb) then return 'already'; end if;
    insert into ba_friends(a, bot) values (uid, tb);
    return 'sent';
  end if;
  begin tu := target::uuid; exception when others then return 'unknown'; end;
  if tu = uid then return 'self'; end if;
  if not exists (select 1 from profiles where user_id = tu) and not exists (select 1 from players where user_id = tu) then return 'unknown'; end if;
  if exists (select 1 from ba_friends where a = uid and b = tu) then return 'already'; end if;
  -- hat der andere mir schon eine Anfrage geschickt? Dann sind wir sofort Freunde
  if exists (select 1 from ba_friends where a = tu and b = uid) then
    update ba_friends set status = 'ok', answered_at = coalesce(answered_at, now()) where a = tu and b = uid;
    return 'ok';
  end if;
  insert into ba_friends(a, b) values (uid, tu);
  return 'sent';
end $$;
grant execute on function public.ba_friend_add(text) to authenticated;

-- Anfrage annehmen / ablehnen
create or replace function public.ba_friend_answer(fid bigint, accept boolean) returns text
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then return 'bad'; end if;
  if accept then
    update ba_friends set status = 'ok', answered_at = now() where id = fid and b = uid and status = 'pending';
  else
    delete from ba_friends where id = fid and b = uid and status = 'pending';
  end if;
  return 'ok';
end $$;
grant execute on function public.ba_friend_answer(bigint, boolean) to authenticated;

-- Freund entfernen
create or replace function public.ba_friend_remove(fid bigint) returns text
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then return 'bad'; end if;
  delete from ba_friends where id = fid and (a = uid or b = uid);
  return 'ok';
end $$;
grant execute on function public.ba_friend_remove(bigint) to authenticated;

-- Alles für Freundesliste und Postfach in einem Aufruf
create or replace function public.ba_friends_get() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); res jsonb;
begin
  if uid is null then return '[]'::jsonb; end if;
  select coalesce(jsonb_agg(x order by x->>'sort'), '[]'::jsonb) into res from (
    -- echte Spieler
    select jsonb_build_object(
      'id', f.id, 'st', f.status,
      'dir', case when f.a = uid then 'out' else 'in' end,
      'new', (f.a = uid and f.status = 'ok' and not f.seen_a),
      'pid', case when f.a = uid then f.b::text else f.a::text end,
      'name', coalesce(p.name, pl.name, 'Spieler'), 'fr', coalesce(p.frame, 'basic'),
      'tro', coalesce(pl.trophies, p.trophies, 0), 'la', p.updated_at,
      'sort', case when f.status = 'pending' then '0' else '1' end || lpad((100000 - coalesce(pl.trophies, p.trophies, 0))::text, 6, '0')
    ) x
    from ba_friends f
    left join profiles p on p.user_id = case when f.a = uid then f.b else f.a end
    left join players pl on pl.user_id = case when f.a = uid then f.b else f.a end
    where f.bot is null and (f.a = uid or f.b = uid)
    union all
    -- Bots
    select jsonb_build_object(
      'id', f.id, 'st', f.status, 'dir', 'out',
      'new', (f.status = 'ok' and not f.seen_a),
      'pid', 'bot:' || b.id, 'name', b.name, 'fr', b.frame, 'tro', b.trophies, 'la', b.last_active,
      'sort', case when f.status = 'pending' then '0' else '1' end || lpad((100000 - b.trophies)::text, 6, '0')
    )
    from ba_friends f join bots b on b.id = f.bot
    where f.a = uid
  ) s;
  return res;
end $$;
grant execute on function public.ba_friends_get() to authenticated;

-- „angenommen“-Nachrichten als gelesen markieren
create or replace function public.ba_friends_seen() returns void
language sql security definer set search_path = public as $$
  update ba_friends set seen_a = true where a = auth.uid() and status = 'ok' and not seen_a
$$;
grant execute on function public.ba_friends_seen() to authenticated;

select count(*) as "Bots", max(trophies) as "Höchster Bot-Ruhm", (select count(*) from public.ba_friends) as "Freundschaften" from public.bots;
