-- 1.31.1 (Hotfix, schon angewendet): ba_owns zählt im Beta-Gratis-Modus alle Shop-Sachen als besessen,
-- damit Rahmen/Embleme/Hintergründe auch bei anderen Spielern sichtbar sind (ba_guard_style).
create or replace function public.ba_owns(uid uuid, item text)
 returns boolean
 language sql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
  select exists(select 1 from ba_inventory where user_id = uid and item_id = item)
      or (coalesce((select v='true' from ba_shop_cfg where k='beta_free'),false)
          and item <> 'em_herold'
          and exists(select 1 from ba_shop_items where id = item and kind in ('fr','em','bg','ball')))
$function$;

-- 1.32: Freunde werben
-- Werber: 500 Münzen + Emblem „Herold“ (em_herold, nie im Shop), sobald der Geworbene Level 5 erreicht (197 XP).
-- Geworbener: 250 Münzen direkt beim Beitritt über den Einladungs-Link.
-- Münzen laufen über ba_wallet.coins_pending und werden vom Spiel mit ba_claim_coins abgeholt.

create table if not exists public.ba_ref_codes(
  user_id uuid primary key,
  code text unique not null,
  created_at timestamptz not null default now());
create table if not exists public.ba_refs(
  invitee uuid primary key,
  inviter uuid not null,
  created_at timestamptz not null default now(),
  paid boolean not null default false,
  paid_at timestamptz);
create index if not exists ba_refs_inviter on public.ba_refs(inviter);
alter table public.ba_ref_codes enable row level security;
alter table public.ba_refs enable row level security;

insert into public.ba_shop_items(id,kind,name,price,grant_coins,active,sort)
select 'em_herold','em','Herold',9999,0,false,99
where not exists (select 1 from public.ba_shop_items where id='em_herold');

-- Beta-Gratis: der Herold bleibt exklusiv fürs Werben
create or replace function public.ba_shop_state()
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid();
        bf boolean := coalesce((select v='true' from ba_shop_cfg where k='beta_free'),false);
begin
  return jsonb_build_object(
    'can', ba_shop_can(),
    'live', coalesce((select v='true' from ba_shop_cfg where k='live'),false),
    'beta_free', bf,
    'diamonds', coalesce((select diamonds from ba_wallet where user_id=uid),0),
    'bought', coalesce((select jsonb_agg(item_id) from ba_inventory where user_id=uid),'[]'::jsonb),
    'owned', coalesce((select jsonb_agg(x) from (
        select item_id x from ba_inventory where user_id=uid
        union
        select id from ba_shop_items where bf and kind in ('fr','em','bg','ball') and id<>'em_herold') q),'[]'::jsonb),
    'items', (select jsonb_agg(jsonb_build_object('id',id,'kind',kind,'name',name,'price',price,'coins',grant_coins) order by kind,sort) from ba_shop_items where active),
    'packs', (select jsonb_agg(jsonb_build_object('id',id,'eur',eur_cents,'diamonds',diamonds) order by sort) from ba_packs where active and kind='gems'),
    'bundles', (select jsonb_agg(jsonb_build_object('id',b.id,'eur',b.eur_cents,'items',b.grant_items,'coins',b.grant_coins,
        'bought', exists(select 1 from ba_purchases pu where pu.user_id=uid and pu.ref=b.id)) order by sort) from ba_packs b where active and kind='bundle'));
end $function$;

-- Eigener Einladungs-Code + Stand der Geworbenen; zahlt fällige Belohnungen aus
create or replace function public.ba_ref_state()
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); c text; n int := 0; r record;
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
  for r in select f.invitee from ba_refs f join profiles p on p.user_id=f.invitee
           where f.inviter=uid and not f.paid and coalesce(p.xp,0)>=197 for update of f loop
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

-- Über einen Einladungs-Link beitreten: nur neue Spieler, nur einmal, nicht sich selbst
create or replace function public.ba_ref_join(code text)
 returns text
 language plpgsql
 security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); inv uuid; made timestamptz; x int;
begin
  if uid is null then return 'login'; end if;
  select user_id into inv from ba_ref_codes where ba_ref_codes.code=upper(trim(ba_ref_join.code));
  if inv is null then return 'code'; end if;
  if inv=uid then return 'self'; end if;
  if exists(select 1 from ba_refs where invitee=uid) then return 'done'; end if;
  if exists(select 1 from ba_refs where invitee=inv and inviter=uid) then return 'self'; end if;
  select created_at into made from auth.users where id=uid;
  select coalesce(xp,0) into x from profiles where user_id=uid;
  if made is null or made < now()-interval '3 days' or coalesce(x,0) >= 197 then return 'old'; end if;
  insert into ba_refs(invitee,inviter) values (uid,inv);
  insert into ba_wallet(user_id) values (uid) on conflict (user_id) do nothing;
  update ba_wallet set coins_pending=coins_pending+250, updated_at=now() where user_id=uid;
  return 'ok';
end $function$;

revoke all on function public.ba_ref_state() from public, anon;
revoke all on function public.ba_ref_join(text) from public, anon;
grant execute on function public.ba_ref_state() to authenticated;
grant execute on function public.ba_ref_join(text) to authenticated;
