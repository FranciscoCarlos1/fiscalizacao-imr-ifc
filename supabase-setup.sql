create table if not exists public.sgf_imr_shared_state (
  id text primary key check (id = 'global'),
  payload jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

create or replace function public.sgf_imr_touch_shared_state()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = pg_catalog.clock_timestamp();
  return new;
end;
$$;

drop trigger if exists sgf_imr_touch_shared_state
  on public.sgf_imr_shared_state;
create trigger sgf_imr_touch_shared_state
  before update on public.sgf_imr_shared_state
  for each row execute function public.sgf_imr_touch_shared_state();

alter table public.sgf_imr_shared_state enable row level security;

revoke all on public.sgf_imr_shared_state from public, anon;
grant select, insert, update on public.sgf_imr_shared_state to authenticated;

drop policy if exists "Authenticated users can read SGF data"
  on public.sgf_imr_shared_state;
create policy "Authenticated users can read SGF data"
  on public.sgf_imr_shared_state
  for select to authenticated
  using (id = 'global');

drop policy if exists "Authenticated users can create SGF data"
  on public.sgf_imr_shared_state;
create policy "Authenticated users can create SGF data"
  on public.sgf_imr_shared_state
  for insert to authenticated
  with check (id = 'global');

drop policy if exists "Authenticated users can update SGF data"
  on public.sgf_imr_shared_state;
create policy "Authenticated users can update SGF data"
  on public.sgf_imr_shared_state
  for update to authenticated
  using (id = 'global')
  with check (id = 'global');
