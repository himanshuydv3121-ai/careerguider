-- Disha Ikigai: run once in Supabase SQL Editor on a NEW project.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  role text not null check (role in ('student','parent','counsellor')),
  full_name text not null default '',
  verified boolean not null default false,  -- counsellors: set by admin only
  share_code text not null unique default replace(gen_random_uuid()::text,'-',''),
  created_at timestamptz not null default now()
);
-- A child profile is owned by a parent. An adult student owns their own.
create table public.students (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 60),
  class_level text,
  consent_version text not null,
  consent_at timestamptz not null default now()
);
create table public.results (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students on delete cascade,
  scores jsonb not null,
  matches jsonb not null,
  created_at timestamptz not null default now()
);
create table public.shares (
  student_id uuid references public.students on delete cascade,
  counsellor_id uuid references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (student_id, counsellor_id)
);
create table public.notes (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students on delete cascade,
  counsellor_id uuid not null default auth.uid() references public.profiles on delete cascade,
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now()
);
create index on public.students (owner_id);
create index on public.results (student_id);
create index on public.shares (counsellor_id);
create index on public.notes (student_id);

-- Profile is created at sign-up. Only adults may hold accounts.
create function private.new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if coalesce(new.raw_user_meta_data->>'adult','') <> 'true' then
    raise exception 'Account holder must be 18 or older';
  end if;
  insert into public.profiles (id, role, full_name)
  values (new.id, new.raw_user_meta_data->>'role',
          coalesce(new.raw_user_meta_data->>'full_name',''));
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
for each row execute function private.new_user();

create function private.owns(sid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.students where id = sid and owner_id = auth.uid())
$$;
create function private.shared(sid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.shares s join public.profiles p on p.id = s.counsellor_id
    where s.student_id = sid and s.counsellor_id = auth.uid()
      and p.role = 'counsellor' and p.verified)
$$;
create function private.share_student(sid uuid, code text) returns void
language plpgsql security definer set search_path = '' as $$
declare c uuid;
begin
  if not private.owns(sid) then raise exception 'Not allowed'; end if;
  select id into c from public.profiles
   where share_code = code and role = 'counsellor' and verified;
  if c is null then raise exception 'Counsellor code not found'; end if;
  insert into public.shares (student_id, counsellor_id) values (sid, c)
  on conflict do nothing;
end $$;
create function public.share_with_counsellor(p_student uuid, p_code text) returns void
language sql security invoker set search_path = '' as $$
  select private.share_student(p_student, p_code)
$$;
revoke execute on all functions in schema private from public;
grant execute on function private.owns(uuid), private.shared(uuid),
  private.share_student(uuid,text) to authenticated;
revoke execute on function public.share_with_counsellor(uuid,text) from public, anon;
grant execute on function public.share_with_counsellor(uuid,text) to authenticated;

alter table public.profiles enable row level security;
alter table public.students enable row level security;
alter table public.results  enable row level security;
alter table public.shares   enable row level security;
alter table public.notes    enable row level security;
revoke all on public.profiles, public.students, public.results, public.shares, public.notes from anon, authenticated;

grant select, update (full_name) on public.profiles to authenticated;
grant select, delete, insert (display_name, class_level, consent_version),
  update (display_name, class_level) on public.students to authenticated;
grant select, delete, insert (student_id, scores, matches) on public.results to authenticated;
grant select, delete on public.shares to authenticated;
grant select, insert (student_id, body) on public.notes to authenticated;

create policy p_read on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy p_edit on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy s_read on public.students for select to authenticated
  using (owner_id = (select auth.uid()) or private.shared(id));
create policy s_add on public.students for insert to authenticated with check (
  owner_id = (select auth.uid()) and exists (select 1 from public.profiles
    where id = (select auth.uid()) and role in ('parent','student')));
create policy s_edit on public.students for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy s_del on public.students for delete to authenticated using (owner_id = (select auth.uid()));
create policy r_read on public.results for select to authenticated
  using (private.owns(student_id) or private.shared(student_id));
create policy r_add on public.results for insert to authenticated with check (private.owns(student_id));
create policy r_del on public.results for delete to authenticated using (private.owns(student_id));
create policy h_read on public.shares for select to authenticated
  using (counsellor_id = (select auth.uid()) or private.owns(student_id));
create policy h_del on public.shares for delete to authenticated using (private.owns(student_id));
create policy n_read on public.notes for select to authenticated
  using (private.owns(student_id) or private.shared(student_id));
create policy n_add on public.notes for insert to authenticated
  with check (counsellor_id = (select auth.uid()) and private.shared(student_id));
