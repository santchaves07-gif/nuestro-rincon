-- Run this file once in Supabase SQL Editor. The anon key is safe only with these policies enabled.
create extension if not exists pgcrypto with schema extensions;
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  avatar_path text,
  created_at timestamptz not null default now(),
  couple_id uuid
);
create table public.couples (
  id uuid primary key default gen_random_uuid(), name text not null check(length(name)<=80),
  anniversary date, partner_one_name text not null default '', partner_two_name text not null default '',
  owner_id uuid not null references auth.users(id), partner_id uuid references auth.users(id),
  created_at timestamptz not null default now(), check(owner_id is distinct from partner_id)
);
alter table public.profiles add constraint profiles_couple_fk foreign key(couple_id) references public.couples(id) on delete set null;
create table public.invitations (
 id uuid primary key default gen_random_uuid(), couple_id uuid not null references public.couples(id) on delete cascade,
 code_hash text not null unique, expires_at timestamptz not null, used_at timestamptz,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.entries (
 id uuid primary key default gen_random_uuid(), couple_id uuid not null references public.couples(id) on delete cascade,
 kind text not null check(kind in ('plan','memory','event','dream','message','reason','song','surprise')),
 title text not null check(length(title) between 1 and 120), description text not null default '',
 category text not null default '', status text not null default 'Pendiente', event_date date,
 location text not null default '', image_path text, image_preview text, favorite boolean not null default false,
 created_by uuid not null default auth.uid() references auth.users(id), created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index entries_couple_kind_created on public.entries(couple_id,kind,created_at desc);
alter table public.entries add column recurrence text not null default 'none';
alter table public.entries add constraint entries_recurrence_check check(recurrence in ('none','monthly'));
create table public.daily_notes (
 couple_id uuid not null references public.couples(id) on delete cascade, note_date date not null,
 body text not null default '', updated_by uuid not null default auth.uid() references auth.users(id),
 updated_at timestamptz not null default now(), primary key(couple_id,note_date)
);
create table public.answers (
 id uuid primary key default gen_random_uuid(), couple_id uuid not null references public.couples(id) on delete cascade,
 question_date date not null, question text not null, body text not null,
 created_by uuid not null default auth.uid() references auth.users(id), created_at timestamptz not null default now(),
 unique(couple_id,question_date,created_by)
);
-- Keep private letter content in a separate table so locked bodies cannot be read from public APIs.
create table public.letters (
 id uuid primary key default gen_random_uuid(), couple_id uuid not null references public.couples(id) on delete cascade,
 sender_id uuid not null references auth.users(id),
 recipient_id uuid not null references auth.users(id), opens_at timestamptz not null default now(),
 created_at timestamptz not null default now(), check(sender_id<>recipient_id)
);
create table public.letter_bodies (
 letter_id uuid primary key references public.letters(id) on delete cascade,
 title text not null check(length(title) between 1 and 120), body text not null check(length(body)<=20000)
);

create or replace function public.is_couple_member(cid uuid) returns boolean
language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.profiles p where p.id=auth.uid() and p.couple_id=cid)
$$;
revoke all on function public.is_couple_member(uuid) from public;
grant execute on function public.is_couple_member(uuid) to authenticated;

create or replace function public.on_signup() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into public.profiles(id,display_name) values(new.id,coalesce(new.raw_user_meta_data->>'display_name','')); return new; end $$;
create trigger auth_user_profile after insert on auth.users for each row execute function public.on_signup();

create or replace function public.create_couple(p_name text,p_anniversary date,p_first_name text,p_second_name text)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare uid uuid:=auth.uid(); cid uuid; raw_code text:=encode(extensions.gen_random_bytes(24),'hex');
begin
 if uid is null then raise exception 'Debes iniciar sesión.'; end if;
 if exists(select 1 from profiles where id=uid and couple_id is not null) then raise exception 'Esta cuenta ya pertenece a un espacio.'; end if;
 insert into couples(name,anniversary,partner_one_name,partner_two_name,owner_id) values(left(trim(p_name),80),p_anniversary,left(trim(p_first_name),80),left(trim(p_second_name),80),uid) returning id into cid;
 update profiles set couple_id=cid,display_name=left(trim(p_first_name),80) where id=uid;
 insert into invitations(couple_id,code_hash,expires_at,created_by) values(cid,encode(extensions.digest(raw_code,'sha256'),'hex'),now()+interval '48 hours',uid);
 return jsonb_build_object('couple_id',cid,'invite_code',raw_code);
end $$;

-- Private per-device Web Push subscriptions.
create table public.push_subscriptions (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 couple_id uuid not null references public.couples(id) on delete cascade,
 endpoint text not null unique,
 subscription jsonb not null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index push_subscriptions_recipient_idx on public.push_subscriptions(user_id,couple_id);
alter table public.push_subscriptions enable row level security;
create policy push_subscription_owner_access on public.push_subscriptions for all to authenticated
 using(user_id=auth.uid() and public.is_couple_member(couple_id))
 with check(user_id=auth.uid() and public.is_couple_member(couple_id));
grant select,insert,update,delete on public.push_subscriptions to authenticated;
revoke all on function public.create_couple(text,date,text,text) from public; grant execute on function public.create_couple(text,date,text,text) to authenticated;

create or replace function public.delete_couple() returns void language plpgsql security definer set search_path=public as $$
declare uid uuid:=auth.uid(); cid uuid;
begin
 if uid is null then raise exception 'Debes iniciar sesión.'; end if;
 select couple_id into cid from public.profiles where id=uid;
 if cid is null then raise exception 'Esta cuenta no tiene un rincón activo.'; end if;
 delete from public.couples where id=cid and owner_id=uid;
 if not found then raise exception 'Solo quien creó el rincón puede eliminarlo.'; end if;
end $$;
revoke all on function public.delete_couple() from public;
grant execute on function public.delete_couple() to authenticated;

create or replace function public.create_invitation() returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare uid uuid:=auth.uid(); cid uuid; code text:=encode(extensions.gen_random_bytes(24),'hex');
begin select couple_id into cid from profiles where id=uid; if cid is null then raise exception 'No perteneces a un espacio.'; end if;
 if exists(select 1 from couples where id=cid and partner_id is not null) then raise exception 'El espacio ya tiene dos integrantes.'; end if;
 insert into invitations(couple_id,code_hash,expires_at,created_by) values(cid,encode(extensions.digest(code,'sha256'),'hex'),now()+interval '48 hours',uid);
 return jsonb_build_object('invite_code',code);
end $$;
revoke all on function public.create_invitation() from public; grant execute on function public.create_invitation() to authenticated;

create or replace function public.accept_invitation(p_code text) returns void language plpgsql security definer set search_path=public,extensions as $$
declare uid uuid:=auth.uid(); inv invitations%rowtype;
begin
 if uid is null then raise exception 'Debes iniciar sesión.'; end if;
 if exists(select 1 from profiles where id=uid and couple_id is not null) then raise exception 'Esta cuenta ya pertenece a un espacio.'; end if;
 select * into inv from invitations where code_hash=encode(extensions.digest(p_code,'sha256'),'hex') for update;
 if not found or inv.used_at is not null or inv.expires_at<=now() then raise exception 'La invitación no es válida o venció.'; end if;
 update couples set partner_id=uid where id=inv.couple_id and partner_id is null;
 if not found then raise exception 'El espacio ya tiene dos integrantes.'; end if;
 update profiles set couple_id=inv.couple_id where id=uid;
 update invitations set used_at=now() where id=inv.id;
end $$;
revoke all on function public.accept_invitation(text) from public; grant execute on function public.accept_invitation(text) to authenticated;

create or replace function public.submit_letter(p_title text,p_body text,p_recipient uuid,p_opens_at timestamptz)
returns uuid language plpgsql security definer set search_path=public as $$
declare uid uuid:=auth.uid(); cid uuid; lid uuid;
begin select couple_id into cid from profiles where id=uid;
 if cid is null or not exists(select 1 from profiles where id=p_recipient and couple_id=cid) or p_recipient=uid then raise exception 'Destinatario inválido.'; end if;
 if p_opens_at<now() then raise exception 'La fecha de apertura debe ser futura.'; end if;
 insert into letters(couple_id,sender_id,recipient_id,opens_at) values(cid,uid,p_recipient,p_opens_at) returning id into lid;
 insert into letter_bodies(letter_id,title,body) values(lid,left(trim(p_title),120),p_body); return lid;
end $$;
revoke all on function public.submit_letter(text,text,uuid,timestamptz) from public; grant execute on function public.submit_letter(text,text,uuid,timestamptz) to authenticated;
create or replace function public.delete_letter(p_letter uuid) returns void language plpgsql security definer set search_path=public as $$
begin
 delete from letters where id=p_letter and public.is_couple_member(couple_id);
 if not found then raise exception 'No se encontró la carta.'; end if;
end $$;
revoke all on function public.delete_letter(uuid) from public; grant execute on function public.delete_letter(uuid) to authenticated;

-- Body access is checked by the database clock; senders can inspect their own letters at any time.
alter table public.letters enable row level security; alter table public.letter_bodies enable row level security;
create policy letter_metadata on public.letters for select to authenticated using(public.is_couple_member(couple_id));
create policy letter_body_open on public.letter_bodies for select to authenticated using(exists(select 1 from letters l where l.id=letter_id and public.is_couple_member(l.couple_id) and (l.sender_id=auth.uid() or l.opens_at<=now())));
grant select(id,couple_id,sender_id,recipient_id,opens_at,created_at) on public.letters to authenticated;
grant select(letter_id,title,body) on public.letter_bodies to authenticated;

alter table profiles enable row level security; alter table couples enable row level security;
alter table invitations enable row level security; alter table entries enable row level security;
alter table daily_notes enable row level security; alter table answers enable row level security;
create policy profile_self_read on profiles for select to authenticated using(id=auth.uid());
create policy profile_self_edit on profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
-- Clients may edit the display name only; membership changes are RPC-only.
revoke update on profiles from authenticated; grant update(display_name,avatar_path) on profiles to authenticated;
create policy couple_member_read on couples for select to authenticated using(public.is_couple_member(id));
create policy couple_member_edit on couples for update to authenticated using(public.is_couple_member(id)) with check(public.is_couple_member(id));
revoke update on couples from authenticated; grant update(name,anniversary,partner_one_name,partner_two_name) on couples to authenticated;
create policy entry_member_read on entries for select to authenticated using(public.is_couple_member(couple_id));
create policy entry_member_add on entries for insert to authenticated with check(public.is_couple_member(couple_id) and created_by=auth.uid());
create policy entry_member_edit on entries for update to authenticated using(public.is_couple_member(couple_id)) with check(public.is_couple_member(couple_id));
create policy entry_member_remove on entries for delete to authenticated using(public.is_couple_member(couple_id));
create policy note_member_all on daily_notes for all to authenticated using(public.is_couple_member(couple_id)) with check(public.is_couple_member(couple_id) and updated_by=auth.uid());
create policy answer_member_read on answers for select to authenticated using(public.is_couple_member(couple_id));
create policy answer_member_add on answers for insert to authenticated with check(public.is_couple_member(couple_id) and created_by=auth.uid());
create policy answer_member_edit on answers for update to authenticated using(public.is_couple_member(couple_id) and created_by=auth.uid()) with check(public.is_couple_member(couple_id) and created_by=auth.uid());
-- No browser access to invitation hashes/codes. Functions above are the only mutation path.
revoke all on invitations from anon,authenticated;
grant select on profiles,couples,entries,daily_notes,answers to authenticated;
grant insert,update,delete on entries,daily_notes,answers to authenticated;
grant usage,select on all sequences in schema public to authenticated;

create or replace function public.keep_entry_owner_and_space() returns trigger language plpgsql as $$
begin
 if new.couple_id<>old.couple_id or new.created_by<>old.created_by then raise exception 'No se puede cambiar el espacio ni el autor.'; end if;
 new.updated_at=now(); return new;
end $$;
create trigger entries_immutable_owner before update on entries for each row execute function public.keep_entry_owner_and_space();

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('memories','memories',false,12582912,array['image/jpeg','image/png','image/webp','image/avif'])
on conflict(id) do update set public=false,file_size_limit=12582912,allowed_mime_types=array['image/jpeg','image/png','image/webp','image/avif'];
create policy memory_objects_read on storage.objects for select to authenticated using(bucket_id='memories' and public.is_couple_member((storage.foldername(name))[1]::uuid));
create policy memory_objects_add on storage.objects for insert to authenticated with check(bucket_id='memories' and public.is_couple_member((storage.foldername(name))[1]::uuid));
create policy memory_objects_remove on storage.objects for delete to authenticated using(bucket_id='memories' and public.is_couple_member((storage.foldername(name))[1]::uuid));

do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='entries') then alter publication supabase_realtime add table public.entries; end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='daily_notes') then alter publication supabase_realtime add table public.daily_notes; end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='letters') then alter publication supabase_realtime add table public.letters; end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='answers') then alter publication supabase_realtime add table public.answers; end if;
end $$;
