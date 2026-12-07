-- Safe to run once on the existing Nuestro Rincón project.
alter table public.entries
  add column if not exists recurrence text not null default 'none';

do $$ begin
  if not exists (
    select 1 from pg_constraint
    where conname='entries_recurrence_check'
      and conrelid='public.entries'::regclass
  ) then
    alter table public.entries
      add constraint entries_recurrence_check
      check (recurrence in ('none','monthly'));
  end if;
end $$;

create or replace function public.delete_couple()
returns void
language plpgsql
security definer
set search_path=public
as $$
declare
  uid uuid:=auth.uid();
  cid uuid;
begin
  if uid is null then raise exception 'Debes iniciar sesión.'; end if;
  select couple_id into cid from public.profiles where id=uid;
  if cid is null then raise exception 'Esta cuenta no tiene un rincón activo.'; end if;
  delete from public.couples where id=cid and owner_id=uid;
  if not found then raise exception 'Solo quien creó el rincón puede eliminarlo.'; end if;
end
$$;

revoke all on function public.delete_couple() from public;
grant execute on function public.delete_couple() to authenticated;
