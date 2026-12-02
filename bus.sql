-- Bus number chosen at check-in (applied 2 Dec 2026)
alter table public.registrations add column if not exists bus smallint check (bus between 1 and 20);
