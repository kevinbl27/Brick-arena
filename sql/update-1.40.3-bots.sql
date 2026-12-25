-- 1.40.3: Bots ranken 10 % besser (können bis Meister mitmischen) + 1.39: Saison-Ende – bis 900 Ruhm bleibt alles, darüber wird der Teil über 900 halbiert (Bots wie echte Spieler)
CREATE OR REPLACE FUNCTION public.ba_bot_run(hrs real, hour_now integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
      r.trophies := case when r.trophies > 900 then 900 + round((r.trophies - 900) / 2.0)::int else r.trophies end;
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
      rel := least(r.skill * 1.10, cap) / opp + noise; -- 1.40.3: Bots 10 % stärker im Ranking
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
end $function$
;
