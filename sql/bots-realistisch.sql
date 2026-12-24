-- Brick Arena – Bots realistischer: Solo-Werte für jeden Bot + mehr Rahmen
-- Einmal im Supabase SQL Editor ausführen (kann gefahrlos mehrfach laufen). Ersetzt bots-solo.sql.
--
-- Solo (fest pro Bot, wächst mit der Zahl seiner Spiele):
--   * die meisten Bots: 2.500 – 10.000 Punkte
--   * einige gute: 10.000 – 25.000
--   * 1–2 Ausnahme-Bots: 26.000 – 30.000 (nie mehr)
-- Rahmen: passend zur Liga, deutlich weniger "Basic" (je höher, desto seltener).
-- Ein Wächter in der Datenbank sorgt dafür, dass das auch nach jedem Bot-Spiel so bleibt.

create or replace function public.ba_guard_bots_solo() returns trigger language plpgsql as $$
declare
  s double precision; tgt double precision; grow double precision; w double precision; t int; fr text;
begin
  -- Solo
  s := ((new.id::bigint * 48271 + 12345) % 10007) / 10007.0;
  if new.id % 197 = 42 then tgt := 26000 + (new.id % 5) * 950;               -- Ausnahme-Bots
  elsif s < 0.86 then tgt := 2500 + (s / 0.86) * 7300;                        -- die meisten < 10.000
  else tgt := 10000 + ((s - 0.86) / 0.14) * 15000; end if;                    -- gute bis 25.000
  grow := least(1.0, 0.3 + coalesce(new.games, 0) / 350.0);
  new.best_solo := least(30000, round(tgt * grow))::int;
  new.max_round := floor(sqrt(new.best_solo / 4.0))::int + (new.id % 4)::int;
  -- Rahmen
  w := ((new.id::bigint * 2654435761) % 1000) / 1000.0;
  t := public.ba_tier(greatest(new.peak, new.trophies));
  fr := case t
    when 0 then case when w < .45 then 'basic' when w < .70 then 'frost' when w < .85 then 'lava' when w < .95 then 'drache' else 'kosmos' end
    when 1 then case when w < .30 then 'basic' when w < .55 then 'frost' when w < .73 then 'lava' when w < .90 then 'drache' else 'kosmos' end
    when 2 then case when w < .18 then 'basic' when w < .38 then 'frost' when w < .56 then 'lava' when w < .86 then 'drache' else 'kosmos' end
    when 3 then case when w < .10 then 'basic' when w < .22 then 'frost' when w < .36 then 'lava' when w < .56 then 'drache' when w < .82 then 'krone' else 'kosmos' end
    when 4 then case when w < .05 then 'basic' when w < .09 then 'frost' when w < .15 then 'lava' when w < .30 then 'drache' when w < .55 then 'krone' when w < .70 then 'kosmos' else 'champ' end
    else case when w < .03 then 'lava' when w < .08 then 'drache' when w < .18 then 'krone' when w < .30 then 'kosmos' when w < .55 then 'champ' else 'unreal' end end;
  new.frame := fr;
  return new;
end $$;
drop trigger if exists ba_guard_bots_solo on public.bots;
create trigger ba_guard_bots_solo before insert or update on public.bots
  for each row execute function public.ba_guard_bots_solo();

-- alle Bots einmal neu berechnen
update public.bots set best_solo = best_solo;

select count(*) as "Bots",
       count(*) filter (where best_solo < 10000) as "Solo unter 10k",
       count(*) filter (where best_solo between 10000 and 25000) as "10k bis 25k",
       count(*) filter (where best_solo > 25000) as "über 25k",
       max(best_solo) as "bester Bot",
       count(*) filter (where frame = 'basic') as "mit Basic-Rahmen" from public.bots;
