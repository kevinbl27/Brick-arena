-- Brick Arena – Mehr Bots (mehr Spielfluss in allen Ligen)
-- Einmal im Supabase SQL Editor ausführen. Fügt bis zu 220 neue Bots hinzu (Ziel: ca. 400 insgesamt).
-- Mehrfach ausführen ist sicher: Ab 400 Bots passiert nichts mehr.
-- Verteilung passend zur neuen Liga-Balance: die meisten Bronze bis Gold, einige Diamant, kein neuer Bot startet in Meister.
do $$
declare
  vn text[] := array['Lena','Tim','Mia','Ben','Emma','Noah','Lea','Finn','Luna','Paul','Hanna','Elias','Mila','Jonas','Sophie','Leon','Clara','Felix','Ida','Theo','Nele','Max','Zoe','Ole','Lotta','Milo','Greta','Anton','Yara','Kai','Moritz','Jule','Luis','Emily','Niklas','Sarah','Tobi','Lukas','Marie','Jannik','Laura','Fabi','Sven','Nico','Aylin','Deniz','Can','Elif','Mats','Pia','Robin','Chris','Dennis','Julia','Vanessa','Marcel','Lisa','Jan','Dominik','Kim','Alex','Sam','Selin','Emre','Mehmet','Lara','Jana','Tom','Erik','Malte','Svenja','Tessa','Henrik','Bjarne','Ronja','Ella','Carla','Oskar','Merle','Nora'];
  wd text[] := array['Gamer','Pro','HD','TV','Live','Zocker','Brick','Arena','Shot','Ace','King','Queen','Boss','Fox','Wolf','Ninja','Hunter','Blitz','Rocket','Panda','Smash','Combo','Sniper','Ball'];
  i int := 0; nm text; t int; tro int; r real; sk real;
begin
  while (select count(*) from public.bots) < 400 and i < 6000 loop
    i := i + 1; t := floor(random()*9)::int;
    nm := case t
      when 0 then vn[1+floor(random()*80)] || (floor(random()*90)+10)::text
      when 1 then lower(vn[1+floor(random()*80)]) || '.' || lower(left(vn[1+floor(random()*80)],1))
      when 2 then vn[1+floor(random()*80)] || wd[1+floor(random()*24)]
      when 3 then 'xX' || vn[1+floor(random()*80)] || 'Xx'
      when 4 then lower(vn[1+floor(random()*80)]) || '_' || (2000+floor(random()*12))::text
      when 5 then 'ttv_' || lower(vn[1+floor(random()*80)])
      when 6 then vn[1+floor(random()*80)] || '_' || lower(wd[1+floor(random()*24)])
      when 7 then 'Der' || vn[1+floor(random()*80)]
      else lower(wd[1+floor(random()*24)]) || lower(vn[1+floor(random()*80)]) end;
    nm := left(nm, 16);
    if exists (select 1 from public.bots where lower(name) = lower(nm))
       or exists (select 1 from public.players where lower(name) = lower(nm))
       or exists (select 1 from public.profiles where lower(name) = lower(nm)) then continue; end if;
    r := random();
    tro := case when r < 0.25 then floor(random()*200)          -- Bronze
                when r < 0.50 then 200 + floor(random()*300)    -- Silber
                when r < 0.85 then 500 + floor(random()*400)    -- Gold (die meisten)
                else 900 + floor(random()*450) end;              -- Diamant (die Guten)
    sk := public.ba_df(tro) * (0.92 + random()*0.12);
    insert into public.bots(name, talent, skill, activity, tz, trophies, peak, season, games, wins)
      values (nm, greatest(sk, 0.55 + 1.75 * power(random(), 2.2)), sk, 4 + random()*26, floor(random()*6)::int - 2,
              tro, tro, public.ba_season_no(), (tro/6 + floor(random()*40))::int, (tro/40 + floor(random()*6))::int)
      on conflict (name) do nothing;
  end loop;
end $$;

select count(*) as "Bots", count(*) filter (where trophies < 500) as "Bronze_Silber", count(*) filter (where trophies >= 500 and trophies < 900) as "Gold",
       count(*) filter (where trophies >= 900 and trophies < 1500) as "Diamant", count(*) filter (where trophies >= 1500) as "Meister_plus" from public.bots;
