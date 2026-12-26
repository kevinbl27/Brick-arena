-- 1.44 Sicherheit: Namen-Filter gegen Schimpfwörter (Server prüft, egal was das Spiel schickt)
create or replace function public.ba_bad_name(n text) returns boolean language sql immutable set search_path to 'public','pg_temp' as $$
  select translate(regexp_replace(lower(coalesce(n,'')),'[^a-z0-9äöüß]','','g'),'0134578@$','oieastbas')
   ~ '(fick|fotze|hure|wichs|wixx|schlampe|nutte|arschloch|missgeburt|spast|schwuchtel|kanake|nigg|neger|hitler|nazi|fuck|shit|bitch|cunt|pussy|penis|vagina|porn|cock|whore|slut|fister|motherf|schwanz|titten|muschi|vergewalt|kinderf|pedo|ficker|bastard|sieg?heil)'
$$;
revoke execute on function public.ba_bad_name(text) from anon, public;
grant execute on function public.ba_bad_name(text) to authenticated;
DO $$ declare d text; begin
  select pg_get_functiondef('public.ba_guard_profiles()'::regprocedure) into d;
  if position('ba_bad_name' in d)=0 then
    d := replace(d, $x$new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);$x$, $x$new.name := left(coalesce(nullif(btrim(new.name), ''), 'Spieler'), 16);
  if public.ba_bad_name(new.name) then new.name := 'Spieler'; end if;$x$);
    execute d;
  end if;
  select pg_get_functiondef('public.ba_rename(text)'::regprocedure) into d;
  if position('ba_bad_name' in d)=0 then
    d := replace(d, $x$if length(n) < 1 or lower(n) = 'spieler' then return 'bad'; end if;$x$, $x$if length(n) < 1 or lower(n) = 'spieler' or public.ba_bad_name(n) then return 'bad'; end if;$x$);
    execute d;
  end if;
end $$;
-- bestehende Schimpfwort-Namen auf „Spieler“ setzen
DO $$ begin perform set_config('ba.rename','1',true);
  update public.profiles set name='Spieler' where public.ba_bad_name(name);
  update public.players set name='Spieler' where public.ba_bad_name(name);
  update public.ghosts set name='Spieler' where public.ba_bad_name(name);
end $$;
