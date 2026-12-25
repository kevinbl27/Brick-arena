-- 1.37: Geworbene Freunde stehen automatisch in beiden Freundeslisten
CREATE OR REPLACE FUNCTION public.ba_ref_join(code text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
  -- beide sind sofort Freunde (offene Anfrage wird angenommen, sonst neue Freundschaft)
  update ba_friends set status='ok', answered_at=coalesce(answered_at,now())
   where bot is null and ((a=inv and b=uid) or (a=uid and b=inv));
  if not found then
    insert into ba_friends(a,b,status,answered_at) values (inv,uid,'ok',now());
  end if;
  return 'ok';
end $function$;
revoke execute on function public.ba_ref_join(text) from public, anon;
grant execute on function public.ba_ref_join(text) to authenticated;
