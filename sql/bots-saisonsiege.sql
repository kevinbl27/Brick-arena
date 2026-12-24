-- Brick Arena – Saison-Siege für die neuen Bots nachtragen
-- Einmal im Supabase SQL Editor ausführen.
-- Die 220 neuen Bots haben beim Anlegen Siege bekommen, aber keine Saison-Siege (Fehler von mir).
-- Ab jetzt zählt die Bot-Simulation die Saison-Siege wie immer selbst weiter.
update public.bots
   set swins = least(wins, greatest(1, round(wins * (0.25 + random() * 0.2))::int))
 where swins = 0 and wins > 0;

select count(*) as "Bots", count(*) filter (where swins = 0) as "ohne Saison-Sieg", round(avg(swins)) as "Saison-Siege im Schnitt" from public.bots;
