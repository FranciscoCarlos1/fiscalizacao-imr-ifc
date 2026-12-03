-- Run this script in the Supabase SQL Editor.
-- Existing users are kept; the configured owner receives the administrator role.

create table if not exists public.sgf_imr_shared_state (
  id text primary key check (id = 'global'),
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

alter table public.sgf_imr_shared_state enable row level security;

create table if not exists public.sgf_imr_user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('administrator', 'fiscal_editor', 'consultation')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.sgf_imr_user_roles enable row level security;

do $$
begin
  if not exists (
    select 1
    from auth.users
    where lower(email) = lower('francisco.sousa@ifc.edu.br')
  ) then
    raise exception 'O usuário administrador francisco.sousa@ifc.edu.br precisa existir no Supabase Auth antes de executar esta migração.';
  end if;
end;
$$;

insert into public.sgf_imr_user_roles (user_id, role)
select
  id,
  case
    when lower(email) = lower('francisco.sousa@ifc.edu.br') then 'administrator'
    else 'fiscal_editor'
  end
from auth.users
where email is not null
on conflict (user_id) do nothing;

update public.sgf_imr_user_roles
set role = 'administrator', updated_at = now()
where user_id = (
  select id
  from auth.users
  where lower(email) = lower('francisco.sousa@ifc.edu.br')
  limit 1
);

create or replace function public.sgf_imr_current_user_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select role
  from public.sgf_imr_user_roles
  where user_id = (select auth.uid())
  limit 1
$$;

revoke all on function public.sgf_imr_current_user_role() from public, anon;
grant execute on function public.sgf_imr_current_user_role() to authenticated, service_role;

revoke all on public.sgf_imr_user_roles from public, anon, authenticated;
grant select on public.sgf_imr_user_roles to authenticated;
grant all on public.sgf_imr_user_roles to service_role;

drop policy if exists "Users read their own SGF role" on public.sgf_imr_user_roles;
create policy "Users read their own SGF role"
  on public.sgf_imr_user_roles
  for select
  to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Authenticated users can read shared state" on public.sgf_imr_shared_state;
drop policy if exists "Administrators and editors can insert shared state" on public.sgf_imr_shared_state;
drop policy if exists "Administrators can insert shared state" on public.sgf_imr_shared_state;
drop policy if exists "Administrators and editors can update shared state" on public.sgf_imr_shared_state;
drop policy if exists "Authenticated users can read SGF data" on public.sgf_imr_shared_state;
drop policy if exists "Authenticated users can create SGF data" on public.sgf_imr_shared_state;
drop policy if exists "Authenticated users can update SGF data" on public.sgf_imr_shared_state;

revoke all on public.sgf_imr_shared_state from public, anon;
grant select, insert, update on public.sgf_imr_shared_state to authenticated;
grant all on public.sgf_imr_shared_state to service_role;

create policy "Authenticated users can read shared state"
  on public.sgf_imr_shared_state
  for select
  to authenticated
  using (public.sgf_imr_current_user_role() in ('administrator', 'fiscal_editor', 'consultation'));

create policy "Administrators can insert shared state"
  on public.sgf_imr_shared_state
  for insert
  to authenticated
  with check (public.sgf_imr_current_user_role() = 'administrator');

create policy "Administrators and editors can update shared state"
  on public.sgf_imr_shared_state
  for update
  to authenticated
  using (public.sgf_imr_current_user_role() in ('administrator', 'fiscal_editor'))
  with check (public.sgf_imr_current_user_role() in ('administrator', 'fiscal_editor'));

create or replace function public.sgf_imr_contract_catalog(payload jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(
    jsonb_object_agg(
      contract_entry.key,
      jsonb_build_object(
        'id', contract_entry.contract_data->'id',
        'status', contract_entry.contract_data->'status',
        'metadata', contract_entry.contract_data->'metadata',
        'materialsTemplate', contract_entry.contract_data->'materialsTemplate',
        'archivedData', case
          when contract_entry.contract_data->>'status' = 'archived'
            then contract_entry.contract_data
          else null
        end,
        'competenceContractFields', coalesce(
          (
            select jsonb_object_agg(competence_entry.key, competence_fields.contract_fields)
            from jsonb_each(coalesce(
              contract_entry.contract_data->'competences',
              '{}'::jsonb
            )) as competence_entry(key, competence_data)
            cross join lateral (
              select jsonb_strip_nulls(jsonb_build_object(
                'cfg-orgao', competence_entry.competence_data->'fields'->'cfg-orgao',
                'cfg-empresa', competence_entry.competence_data->'fields'->'cfg-empresa',
                'cfg-cnpj', competence_entry.competence_data->'fields'->'cfg-cnpj',
                'cfg-contrato', competence_entry.competence_data->'fields'->'cfg-contrato',
                'cfg-pregao', competence_entry.competence_data->'fields'->'cfg-pregao',
                'cfg-processo', competence_entry.competence_data->'fields'->'cfg-processo',
                'cfg-objeto', competence_entry.competence_data->'fields'->'cfg-objeto',
                'cfg-vigencia-inicio', competence_entry.competence_data->'fields'->'cfg-vigencia-inicio',
                'cfg-vigencia-fim', competence_entry.competence_data->'fields'->'cfg-vigencia-fim',
                'cfg-gestor', competence_entry.competence_data->'fields'->'cfg-gestor',
                'cfg-edital-ref', competence_entry.competence_data->'fields'->'cfg-edital-ref'
              )) as contract_fields
            ) as competence_fields
            where exists (
              select 1
              from jsonb_object_keys(competence_fields.contract_fields)
            )
          ),
          '{}'::jsonb
        )
      )
    ),
    '{}'::jsonb
  )
  from jsonb_each(coalesce(payload->'contracts', '{}'::jsonb))
    as contract_entry(key, contract_data)
$$;

revoke all on function public.sgf_imr_contract_catalog(jsonb) from public, anon;
grant execute on function public.sgf_imr_contract_catalog(jsonb) to authenticated, service_role;

create or replace function public.sgf_imr_guard_contract_catalog()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if public.sgf_imr_current_user_role() = 'fiscal_editor'
     and (
       old.payload->'schemaVersion' is distinct from new.payload->'schemaVersion'
       or public.sgf_imr_contract_catalog(old.payload)
         is distinct from public.sgf_imr_contract_catalog(new.payload)
     ) then
    raise exception 'Fiscal editor não pode criar, encerrar ou alterar os metadados dos contratos.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

create or replace function public.sgf_imr_set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists sgf_imr_touch_shared_state on public.sgf_imr_shared_state;
drop trigger if exists sgf_imr_shared_state_guard_contract_catalog on public.sgf_imr_shared_state;
drop trigger if exists sgf_imr_shared_state_set_updated_at on public.sgf_imr_shared_state;
create trigger sgf_imr_shared_state_guard_contract_catalog
  before update on public.sgf_imr_shared_state
  for each row execute function public.sgf_imr_guard_contract_catalog();
create trigger sgf_imr_shared_state_set_updated_at
  before update on public.sgf_imr_shared_state
  for each row execute function public.sgf_imr_set_updated_at();

drop trigger if exists sgf_imr_user_roles_set_updated_at on public.sgf_imr_user_roles;
create trigger sgf_imr_user_roles_set_updated_at
  before update on public.sgf_imr_user_roles
  for each row execute function public.sgf_imr_set_updated_at();
