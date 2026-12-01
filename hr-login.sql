-- HR sign-in: lock the database so only HR accounts can read or change data.
-- Run AFTER the new hr.html (with the sign-in box) is live and the HR accounts exist
-- in Supabase > Authentication > Users. Replaces open-access.sql.
--
-- Public pages keep working through their own functions only:
--   registration: events list + person_name + register_for_event
--   feedback:     events list + feedback_lookup + submit_feedback
--   confirm link: confirm_info + confirm_reply

-- 1) Who may use the HR system (add one row per HR email)
insert into public.hr_admins (email) values
  ('hr@intercom.com.eg')
on conflict (email) do nothing;

-- 2) Remove the open policies
drop policy if exists events_open_write on public.events;
drop policy if exists people_open_all   on public.people;
drop policy if exists regs_open_all     on public.registrations;
drop policy if exists feedback_open_all on public.feedback;

-- 3) HR-only policies (anyone may still read the events list)
drop policy if exists events_read_all   on public.events;
drop policy if exists events_hr_write   on public.events;
drop policy if exists people_hr_all     on public.people;
drop policy if exists regs_hr_all       on public.registrations;
drop policy if exists feedback_hr_all   on public.feedback;
drop policy if exists admins_hr_read    on public.hr_admins;
create policy events_read_all on public.events        for select to anon, authenticated using (true);
create policy events_hr_write on public.events        for all to authenticated using (public.is_hr()) with check (public.is_hr());
create policy people_hr_all   on public.people        for all to authenticated using (public.is_hr()) with check (public.is_hr());
create policy regs_hr_all     on public.registrations for all to authenticated using (public.is_hr()) with check (public.is_hr());
create policy feedback_hr_all on public.feedback      for all to authenticated using (public.is_hr()) with check (public.is_hr());
create policy admins_hr_read  on public.hr_admins     for select to authenticated using (public.is_hr());

-- 4) Table rights: the public key can only read events
revoke all on public.people, public.registrations, public.feedback, public.hr_admins from anon;
revoke insert, update, delete on public.events from anon;
grant select on public.events to anon;
grant select, insert, update, delete on public.events, public.people, public.registrations, public.feedback to authenticated;
grant select on public.hr_admins to authenticated;
grant execute on function public.is_hr() to authenticated;
notify pgrst, 'reload schema';

-- check
select (select count(*) from public.hr_admins) as hr_accounts,
       (select count(*) from pg_policies where schemaname = 'public' and policyname like '%open%') as open_policies_left;
