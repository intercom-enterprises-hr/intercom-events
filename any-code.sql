-- Accept any 4-digit employee code (0000 to 9999). Removes the old 1000 to 8999 range
-- from the live register_for_event and submit_feedback functions without changing anything else in them.
do $$
declare r record; d text;
begin
  for r in select p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname in ('register_for_event','submit_feedback') loop
    d := pg_get_functiondef(r.oid);
    if position('p_code::int < 1000' in d) > 0 then
      d := replace(d, ' or p_code::int < 1000 or p_code::int > 8999', '');
      execute d;
    end if;
  end loop;
end $$;
notify pgrst, 'reload schema';
