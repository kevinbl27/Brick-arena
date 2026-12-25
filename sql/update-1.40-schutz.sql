-- 1.40: Server absichern und aufräumen
-- 1) Bots lassen sich nicht mehr mit frischen anonymen Konten verschieben
CREATE OR REPLACE FUNCTION public.ba_match_report(ids integer[], places integer[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare uid uuid := auth.uid(); my int; k int; r record; pl int; gain int; done int := 0; seen int[] := '{}';
begin
  if uid is null or ids is null or places is null then return 0; end if;
  -- 1.40: nur Konten, die mind. 24 Std. alt sind und schon 3 Arena-Matches gespielt haben, dürfen Bots verschieben
  if not exists (select 1 from auth.users u where u.id = uid and u.created_at < now() - interval '24 hours') then return 0; end if;
  if (select count(*) from ghosts g where g.user_id = uid) < 3 then return 0; end if;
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
end $function$
;
-- 2) Ranglisten-Platz: jeder Spieler zählt einzeln („Spieler“ ohne Namen wurden bisher zusammengelegt), eigener Eintrag zählt nie mit
create or replace function public.ba_rank2(t integer, nm text) returns integer language sql stable security definer set search_path to 'public' as $$
  select 1 + count(distinct k)::int from (
    select case when lower(coalesce(name,'')) in ('', 'spieler') then user_id::text else lower(name) end k, name n, user_id u from players where trophies > t
    union all
    select lower(name), name, null::uuid from bots where trophies > t
  ) x where lower(n) <> lower(coalesce(nm, '')) and (u is null or u <> coalesce(auth.uid(), '00000000-0000-0000-0000-000000000000'::uuid))
$$;
create or replace function public.ba_rank_solo(s integer, nm text) returns integer language sql stable security definer set search_path to 'public' as $$
  select 1 + count(distinct k)::int from (
    select case when lower(coalesce(name,'')) in ('', 'spieler') then user_id::text else lower(name) end k, name n, user_id u from scores where mode = 'solo' and score > s
    union all
    select lower(name), name, null::uuid from bots where best_solo > s
  ) x where lower(n) <> lower(coalesce(nm, '')) and (u is null or u <> coalesce(auth.uid(), '00000000-0000-0000-0000-000000000000'::uuid))
$$;
-- 3) Aufräumen (täglich): nur doppelte/alte Einträge, nie den besten Wert eines Spielers
create or replace function public.ba_cleanup() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare a int; b int; c int;
begin
  -- Solo/Arena-Ergebnisse: pro Spieler und Modus nur den besten Eintrag behalten
  delete from scores s using scores s2 where s.user_id = s2.user_id and s.mode = s2.mode and (s2.score > s.score or (s2.score = s.score and s2.id > s.id));
  get diagnostics a = row_count;
  -- Geister-Läufe: älter als 60 Tage weg, außer den neuesten 20 pro Spieler
  delete from ghosts g where g.created_at < now() - interval '60 days' and g.id not in (select id from (select id, row_number() over (partition by user_id order by created_at desc) r from ghosts) z where r <= 20);
  get diagnostics b = row_count;
  delete from ba_reports where at < now() - interval '7 days';
  get diagnostics c = row_count;
  return jsonb_build_object('scores', a, 'ghosts', b, 'reports', c);
end $$;
revoke all on function public.ba_cleanup() from public, anon, authenticated;
select cron.schedule('ba-cleanup', '17 4 * * *', 'select public.ba_cleanup()');
