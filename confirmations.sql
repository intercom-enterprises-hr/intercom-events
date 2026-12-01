-- Attendance confirmation links (sent by HR on WhatsApp).
-- Each registration gets a private token; the link /confirm?t=<token> opens a page where the employee
-- confirms they are coming and accepts the event's cancellation policy, or says they can't come.

alter table public.events        add column if not exists cancel_fee numeric;            -- e.g. 2500 (EGP). Empty = no fee
alter table public.people        add column if not exists lang text not null default 'en'; -- message language: en / ar
alter table public.people        drop constraint if exists people_lang_check;
alter table public.people        add constraint people_lang_check check (lang in ('en','ar'));
alter table public.registrations add column if not exists confirm_token   uuid not null default gen_random_uuid();
alter table public.registrations add column if not exists confirm_status  text not null default '';  -- '' / yes / no
alter table public.registrations add column if not exists confirmed_at    timestamptz;
alter table public.registrations add column if not exists policy_accepted boolean not null default false;
alter table public.registrations add column if not exists confirm_sent_at timestamptz;
alter table public.registrations drop constraint if exists registrations_confirm_status_check;
alter table public.registrations add constraint registrations_confirm_status_check check (confirm_status in ('','yes','no'));
create unique index if not exists registrations_confirm_token_idx on public.registrations(confirm_token);

-- what the confirm page shows
create or replace function public.confirm_info(p_token uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'ok', true, 'name', r.name, 'code', r.code, 'status', r.confirm_status, 'confirmed_at', r.confirmed_at,
    'lang', coalesce(p.lang, 'en'),
    'event', jsonb_build_object('id', e.id, 'name', e.name, 'date', e.event_date, 'location', e.location, 'fee', e.cancel_fee))
  from public.registrations r
  join public.events e on e.id = r.event_id
  left join public.people p on p.code = r.code
  where r.confirm_token = p_token
$$;

-- the employee's answer: 'yes' (with policy accepted when the event has a fee) or 'no'
create or replace function public.confirm_reply(p_token uuid, p_answer text, p_accept boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.registrations; e public.events;
begin
  select * into r from public.registrations where confirm_token = p_token;
  if not found then return jsonb_build_object('ok', false, 'error', 'not_found'); end if;
  if r.confirm_status = 'yes' then return jsonb_build_object('ok', false, 'error', 'already_confirmed'); end if;
  select * into e from public.events where id = r.event_id;
  if e.event_date is not null and e.event_date < now() - interval '12 hours' then
    return jsonb_build_object('ok', false, 'error', 'event_over'); end if;
  if p_answer = 'yes' then
    if coalesce(e.cancel_fee, 0) > 0 and not coalesce(p_accept, false) then
      return jsonb_build_object('ok', false, 'error', 'policy_required'); end if;
    update public.registrations set attending = 'Yes', status = '', confirm_status = 'yes', confirmed_at = now(),
      policy_accepted = coalesce(p_accept, false) where id = r.id;
  elsif p_answer = 'no' then
    update public.registrations set attending = 'No', status = '', confirm_status = 'no', confirmed_at = now(),
      policy_accepted = false where id = r.id;
  else
    return jsonb_build_object('ok', false, 'error', 'invalid_input');
  end if;
  return jsonb_build_object('ok', true);
end $$;

grant execute on function public.confirm_info(uuid) to anon, authenticated;
grant execute on function public.confirm_reply(uuid, text, boolean) to anon, authenticated;
notify pgrst, 'reload schema';
