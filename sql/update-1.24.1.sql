-- Brick Arena – Update 1.24.1: Ligen schwerer (Meister und Unreal sollen etwas Besonderes sein)
-- Einmal komplett im Supabase SQL Editor ausführen (kann gefahrlos mehrfach laufen).
-- Gilt für echte Spieler (Ruhm-Tabelle im Spiel) und die Bots gleichermaßen:
--  * Gold/Diamant/Meister/Unreal: weniger Ruhm für gute Plätze, mehr Abzug für schlechte
--  * Gegner werden ab oberem Gold stärker, ab Meister deutlich stärker
--  * Siegesserie-Bonus ab Meister kleiner

create or replace function public.ba_df(t int) returns real language sql immutable as $$
  select (0.55 + 1.17 * power(least(1.0, t/1500.0), 1.25)
          + 0.30 * least(1.0, greatest(0, t-700)/800.0)
          + case when t > 1500 then 1.05 * least(1.0, (t-1500)/700.0) + 0.35 * least(1.0, greatest(0, t-2200)/1300.0) else 0 end)::real
$$;

create or replace function public.ba_gain(t int, place int) returns int language sql immutable as $$
  select (array[
    array[28,20,14,9,5,2,0,-2,-4,-6],
    array[24,17,11,6,2,-1,-3,-5,-7,-9],
    array[18,12,7,3,0,-3,-6,-9,-11,-13],
    array[14,9,5,1,-3,-7,-10,-13,-16,-19],
    array[8,5,3,2,1,-3,-8,-12,-16,-20],
    array[6,4,2,1,0,-4,-9,-13,-17,-22]])[public.ba_tier(t)+1][least(10, greatest(1, place))]
$$;

create or replace function public.ba_streak(t int, s int) returns int language sql immutable as $$
  select (array[array[5,10,15],array[4,8,12],array[3,6,9],array[2,4,6],array[1,2,3],array[1,2,3]])[public.ba_tier(t)+1][least(3, greatest(1, s-1))]
$$;

-- Kontrolle: Ruhm für Platz 1 in Gold, Diamant, Meister, Unreal und Platz 5 in Meister
select public.ba_gain(600,1) gold_p1, public.ba_gain(1000,1) diamant_p1, public.ba_gain(1600,1) meister_p1, public.ba_gain(2100,1) unreal_p1, public.ba_gain(1600,5) meister_p5;
