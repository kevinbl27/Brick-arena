-- 1.31: Beta-Gratis-Modus für den Shop
-- Schalter: ba_shop_cfg k='beta_free'. Solange 'true':
--   * ba_shop_state meldet allen Spielern ALLE Rahmen, Embleme, Hintergründe und Bälle als besessen
--     (auch die Sternenkönig-Sachen). In ba_inventory wird NICHTS geschrieben.
--   * Echte Käufe bleiben unverändert in ba_inventory und werden zusätzlich als 'bought' gemeldet.
--   * ba_shop_can ist false -> keine Diamanten-Käufe und kein Stripe-Checkout möglich.
-- Ausschalten: update ba_shop_cfg set v='false' where k='beta_free';
--   -> die Gratis-Sachen verschwinden, gekaufte bleiben. Das Spiel fällt bei nicht mehr besessenen
--      Sachen automatisch auf Standard zurück (myFrame/myEmb/myPbg/myBall prüfen owns()).

update ba_shop_cfg set v='true' where k='beta_free';
insert into ba_shop_cfg(k,v) select 'beta_free','true' where not exists (select 1 from ba_shop_cfg where k='beta_free');

create or replace function public.ba_shop_can()
 returns boolean
 language sql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
  select not coalesce((select v='true' from ba_shop_cfg where k='beta_free'),false)
     and (coalesce((select v='true' from ba_shop_cfg where k='live'),false)
          or exists(select 1 from ba_shop_testers where user_id=auth.uid()));
$function$;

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
        select id from ba_shop_items where bf and kind in ('fr','em','bg','ball')) q),'[]'::jsonb),
    'items', (select jsonb_agg(jsonb_build_object('id',id,'kind',kind,'name',name,'price',price,'coins',grant_coins) order by kind,sort) from ba_shop_items where active),
    'packs', (select jsonb_agg(jsonb_build_object('id',id,'eur',eur_cents,'diamonds',diamonds) order by sort) from ba_packs where active and kind='gems'),
    'bundles', (select jsonb_agg(jsonb_build_object('id',b.id,'eur',b.eur_cents,'items',b.grant_items,'coins',b.grant_coins,
        'bought', exists(select 1 from ba_purchases pu where pu.user_id=uid and pu.ref=b.id)) order by sort) from ba_packs b where active and kind='bundle'));
end $function$;
