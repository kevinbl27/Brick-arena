-- 1.36 (schon angewendet): Sicherheit + Werben gegen Schummeln
revoke execute on function public.ba_is_admin() from public, anon, authenticated;
revoke execute on function public.ba_guard_errors() from public, anon, authenticated;
revoke execute on function public.ba_guard_style() from public, anon, authenticated;
revoke execute on function public.ba_badges() from public, anon;
grant execute on function public.ba_badges() to authenticated;
-- ba_ref_state: Werber-Belohnung erst, wenn der Geworbene Level 5 (197 XP) UND mind. 3 gespeicherte Spiele (scores + ghosts) hat.
-- (Funktionstext siehe update-1.32.sql, Bedingung ergänzt um:
--   and ((select count(*) from scores s where s.user_id=f.invitee) + (select count(*) from ghosts g where g.user_id=f.invitee)) >= 3 )
