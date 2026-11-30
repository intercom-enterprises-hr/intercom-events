-- Lets HR add employees to an event from the HR page.
-- source 'HR' = added by HR as registered before the deadline, 'HR late' = added by HR as registered after the deadline.
alter table public.registrations drop constraint if exists registrations_source_check;
alter table public.registrations add constraint registrations_source_check
  check (source in ('Registration','Walk-in','HR','HR late'));
notify pgrst, 'reload schema';
