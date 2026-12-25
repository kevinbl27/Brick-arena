-- 1.38: Schummel-Schutz vor dem Start der Werbung
-- 1) Solo-Bestenliste: realistische Obergrenze (echter Höchstwert liegt bei ~11 x Runde²)
CREATE OR REPLACE FUNCTION public.ba_guard_scores()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public', 'pg_temp'
AS $function$
declare pn text;
begin
  select name into pn from public.profiles where user_id = new.user_id;
  new.name := left(coalesce(nullif(btrim(coalesce(pn, new.name)), ''), 'Spieler'), 16);
  if new.score < 0 or new.round < 0 or new.round > 400 then
    raise exception 'ungueltiger Wert';
  end if;
  if new.score > 15 * new.round * new.round + 5000 then
    raise exception 'Punkte passen nicht zur Runde';
  end if;
  if exists (select 1 from public.scores s
             where s.user_id = new.user_id and s.created_at > now() - interval '15 seconds') then
    raise exception 'zu schnell';
  end if;
  new.created_at := now();
  return new;
end $function$;

-- 2) Geister: Name immer aus dem Profil, Ruhm nicht über dem echten Ruhm
CREATE OR REPLACE FUNCTION public.ba_guard_ghosts()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public', 'pg_temp'
AS $function$
declare mx numeric; pn text; pt int;
begin
  select name into pn from public.profiles where user_id = new.user_id;
  select trophies into pt from public.players where user_id = new.user_id;
  new.name := left(coalesce(nullif(btrim(coalesce(pn, new.name)), ''), 'Spieler'), 16);
  if new.tro < 0 or new.tro > 20000 then raise exception 'ungueltiger Ruhm'; end if;
  new.tro := least(new.tro, coalesce(pt, 0) + 150);
  if jsonb_array_length(to_jsonb(new.curve)) > 200 then raise exception 'zu lang'; end if;
  select max(x::numeric) into mx from jsonb_array_elements_text(to_jsonb(new.curve)) x;
  if coalesce(mx, 0) > 300000 then raise exception 'unrealistisch'; end if;
  if exists (select 1 from public.ghosts g
             where g.user_id = new.user_id and g.created_at > now() - interval '60 seconds') then
    raise exception 'zu schnell';
  end if;
  new.created_at := now();
  return new;
end $function$;

-- 3) Rangliste: Name immer aus dem Profil (kein Nachahmen fremder Namen)
CREATE OR REPLACE FUNCTION public.ba_guard_players()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public', 'pg_temp'
AS $function$
declare secs double precision; allow int; pn text;
begin
  select name into pn from public.profiles where user_id = new.user_id;
  new.name := left(coalesce(nullif(btrim(coalesce(pn, new.name)), ''), 'Spieler'), 16);
  new.trophies := least(greatest(0, coalesce(new.trophies, 0)), 20000);
  if tg_op = 'INSERT' then
    if not exists (select 1 from public.players p where p.user_id = new.user_id) then
      new.trophies := least(new.trophies, 1499);
    end if;
    new.tro_at := now();
  else
    new.tro_at := old.tro_at;
    if new.trophies > old.trophies then
      if old.tro_at is null then
        allow := 1000;
      else
        secs  := extract(epoch from (now() - old.tro_at));
        allow := least(600, (floor(secs / 45))::int * 60);
      end if;
      new.trophies := least(new.trophies, old.trophies + greatest(allow, 0));
      if new.trophies > old.trophies then new.tro_at := now(); end if;
    end if;
  end if;
  new.updated_at := now();
  return new;
end $function$;

-- 4) Profil: Ruhm/Höchstwert nie über dem echten Ruhm, Namens-Check auch beim Ändern
CREATE OR REPLACE FUNCTION public.ba_guard_profiles()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public', 'pg_temp'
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
    for e in select * from jsonb_array_elements(j) limit 5 loop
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
end $function$;

-- 5) Werben: Belohnung erst, wenn der Geworbene mindestens 1 Tag alt ist und 3 echte Arena-Matches gespielt hat; höchstens 20 bezahlte Werbungen pro Spieler
CREATE OR REPLACE FUNCTION public.ba_ref_state()
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); c text; n int := 0; r record; paidn int;
begin
  if uid is null then return null; end if;
  select code into c from ba_ref_codes where user_id=uid;
  if c is null then
    loop
      c := upper(substr(md5(random()::text || clock_timestamp()::text || uid::text),1,6));
      exit when length(c)=6 and not exists(select 1 from ba_ref_codes where code=c);
    end loop;
    insert into ba_ref_codes(user_id,code) values (uid,c) on conflict (user_id) do nothing;
    select code into c from ba_ref_codes where user_id=uid;
  end if;
  select count(*) into paidn from ba_refs where inviter=uid and paid;
  for r in select f.invitee from ba_refs f join profiles p on p.user_id=f.invitee join auth.users u on u.id=f.invitee
           where f.inviter=uid and not f.paid and coalesce(p.xp,0)>=197
             and u.created_at < now() - interval '24 hours'
             and (select count(*) from ghosts g where g.user_id=f.invitee) >= 3
           order by f.created_at
           for update of f loop
    exit when paidn + n >= 20;
    update ba_refs set paid=true, paid_at=now() where invitee=r.invitee;
    n := n + 1;
  end loop;
  if n>0 then
    insert into ba_wallet(user_id) values (uid) on conflict (user_id) do nothing;
    update ba_wallet set coins_pending=coins_pending+500*n, updated_at=now() where user_id=uid;
    insert into ba_inventory(user_id,item_id) select uid,'em_herold' where not exists(select 1 from ba_inventory where user_id=uid and item_id='em_herold');
  end if;
  return jsonb_build_object('code',c,'paid_now',n,
    'list',coalesce((select jsonb_agg(jsonb_build_object('name',coalesce(p.name,'Spieler'),'xp',coalesce(p.xp,0),'done',f.paid) order by f.created_at desc)
                     from ba_refs f left join profiles p on p.user_id=f.invitee where f.inviter=uid),'[]'::jsonb));
end $function$;
revoke execute on function public.ba_ref_state() from public, anon;
grant execute on function public.ba_ref_state() to authenticated;

-- 6) Indizes für viele Spieler
create index if not exists scores_user_mode_score_idx on public.scores(user_id, mode, score desc);
create index if not exists ghosts_user_created_idx on public.ghosts(user_id, created_at desc);
create index if not exists feedback_user_created_idx on public.feedback(user_id, created_at desc);
create index if not exists players_trophies_idx on public.players(trophies desc);
create index if not exists bots_trophies_idx on public.bots(trophies desc);
create index if not exists bots_best_solo_idx on public.bots(best_solo desc);
create index if not exists profiles_lname_idx on public.profiles(lower(name));
create index if not exists bots_lname_idx on public.bots(lower(name));
create index if not exists ba_friends_b_idx on public.ba_friends(b);
create index if not exists ba_friends_a_created_idx on public.ba_friends(a, created_at);
