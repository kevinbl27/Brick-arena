-- 1.41: Ruhm-Tabelle ab Diamant fairer (gleich wie im Spiel, TGL)
CREATE OR REPLACE FUNCTION public.ba_gain(t integer, place integer)
 RETURNS integer LANGUAGE sql IMMUTABLE SET search_path TO 'public', 'pg_temp'
AS $function$
  select (array[
    array[28,20,14,9,5,2,0,-2,-4,-6],
    array[24,17,11,6,2,-1,-3,-5,-7,-9],
    array[18,12,7,3,0,-3,-6,-9,-11,-13],
    array[14,9,5,2,0,-3,-5,-7,-9,-11],
    array[9,6,4,2,0,-3,-5,-7,-9,-12],
    array[7,5,3,1,0,-3,-5,-7,-10,-13]])[public.ba_tier(t)+1][least(10, greatest(1, place))]
$function$;

-- 1.41: Doppel-Ruhm-Mutator – letzte Matches dürfen bis +160 zeigen
DO $$ declare d text; begin
  select pg_get_functiondef('public.ba_guard_profiles()'::regprocedure) into d;
  execute replace(d, '-64), 80)', '-64), 160)');
end $$;
