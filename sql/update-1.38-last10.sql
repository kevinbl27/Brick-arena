-- 1.38: im Profil die letzten 10 Arena-Matches speichern (vorher 5)
CREATE OR REPLACE FUNCTION public.ba_guard_profiles()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j jsonb; e jsonb; clean jsonb := '[]'::jsonb; pt int;
begin
  new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  if coalesce(current_setting('ba.rename', true), '') <> '1' then
    if tg_op = 'UPDATE' and old.name is not null and old.name <> 'Spieler' then
      new.name := old.name; new.name_at := old.name_at;
    elsif new.name <> 'Spieler' and (exists (select 1 from public.bots where lower(name) = lower(new.name))
          or exists (select 1 from public.profiles where lower(name) = lower(new.name) and user_id <> new.user_id and updated_at > now() - interval '30 days')) then
      new.name := 'Spieler';
    end if;
  end if;
  if new.frame not in ('basic','frost','lava','drache','krone','kosmos','champ','unreal','sakura','blitz','daemon','regenbogen','sternenkoenig') then new.frame := 'basic'; end if;
  select trophies into pt from public.players where user_id = new.user_id;
  new.trophies := least(greatest(new.trophies, 0), coalesce(pt, 0), 20000);
  new.peak := least(greatest(new.peak, new.trophies), greatest(coalesce(case when tg_op = 'UPDATE' then old.peak end, 0), coalesce(pt, 0)), 20000);
  new.swins := least(greatest(new.swins, 0), 100000);
  new.wins := least(greatest(new.wins, 0), 100000);
  new.games := least(greatest(new.games, 0), 1000000);
  new.best_solo := least(greatest(new.best_solo, 0), 100000000);
  new.max_round := least(greatest(new.max_round, 0), 1000);
  new.xp := least(greatest(coalesce(new.xp, 0), 0), 2000000);
  j := coalesce(new.last5, '[]'::jsonb);
  if jsonb_typeof(j) = 'array' then
    for e in select * from jsonb_array_elements(j) limit 10 loop
      if jsonb_typeof(e) = 'object' then
        clean := clean || jsonb_build_array(jsonb_build_object(
          't', least(greatest(coalesce((e->>'t')::bigint, 0), 0), 99999999999999),
          'p', case when (e->>'i')='1' then 0 else least(greatest(coalesce((e->>'p')::int, 10), 1), 10) end, 'i', case when (e->>'i')='1' then 1 else 0 end,
          'g', least(greatest(coalesce((e->>'g')::int, 0), -64), 80)));
      end if;
    end loop;
  end if;
  new.last5 := clean;
  new.updated_at := now();
  return new;
end $function$
;
