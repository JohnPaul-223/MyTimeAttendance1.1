create extension if not exists pgcrypto;

create table if not exists public.profiles (
    id uuid primary key references auth.users (id) on delete cascade,
    email text not null unique,
    name text not null,
    role text not null default 'employee' check (role in ('admin', 'employee')),
    created_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.app_settings (
    id integer primary key check (id = 1),
    center_lat double precision not null,
    center_lng double precision not null,
    radius_m double precision not null,
    time_in time not null,
    time_out time not null,
    updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.attendance_logs (
    id bigint generated always as identity primary key,
    user_id uuid not null references public.profiles (id) on delete cascade,
    type text not null check (type in ('CHECK_IN', 'CHECK_OUT')),
    at_iso timestamptz not null default timezone('utc', now()),
    lat double precision not null,
    lng double precision not null,
    distance_m double precision not null,
    inside boolean not null
);

create index if not exists attendance_logs_user_id_idx on public.attendance_logs (user_id);
create index if not exists attendance_logs_at_iso_idx on public.attendance_logs (at_iso desc);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
    new_role text := 'employee';
begin
    if not exists (select 1 from public.profiles) then
        new_role := 'admin';
    end if;

    insert into public.profiles (id, email, name, role)
    values (
        new.id,
        new.email,
        coalesce(nullif(trim(new.raw_user_meta_data ->> 'name'), ''), split_part(coalesce(new.email, ''), '@', 1), 'User'),
        new_role
    );

    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.profiles
        where id = auth.uid()
          and role = 'admin'
    );
$$;

alter table public.profiles enable row level security;
alter table public.app_settings enable row level security;
alter table public.attendance_logs enable row level security;

drop policy if exists "profiles_select_self_or_admin" on public.profiles;
create policy "profiles_select_self_or_admin"
on public.profiles
for select
to authenticated
using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_update_admin" on public.profiles;
create policy "profiles_update_admin"
on public.profiles
for update
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "profiles_delete_admin" on public.profiles;
create policy "profiles_delete_admin"
on public.profiles
for delete
to authenticated
using (public.is_admin());

drop policy if exists "settings_select_authenticated" on public.app_settings;
create policy "settings_select_authenticated"
on public.app_settings
for select
to authenticated
using (true);

drop policy if exists "settings_update_admin" on public.app_settings;
create policy "settings_update_admin"
on public.app_settings
for update
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "settings_insert_admin" on public.app_settings;
create policy "settings_insert_admin"
on public.app_settings
for insert
to authenticated
with check (public.is_admin());

drop policy if exists "attendance_select_self_or_admin" on public.attendance_logs;
create policy "attendance_select_self_or_admin"
on public.attendance_logs
for select
to authenticated
using (user_id = auth.uid() or public.is_admin());

drop policy if exists "attendance_insert_self_or_admin" on public.attendance_logs;
create policy "attendance_insert_self_or_admin"
on public.attendance_logs
for insert
to authenticated
with check (user_id = auth.uid() or public.is_admin());

drop policy if exists "attendance_delete_self_or_admin" on public.attendance_logs;
create policy "attendance_delete_self_or_admin"
on public.attendance_logs
for delete
to authenticated
using (user_id = auth.uid() or public.is_admin());

insert into public.app_settings (id, center_lat, center_lng, radius_m, time_in, time_out)
values (1, 14.5995, 120.9842, 100, '09:00', '18:00')
on conflict (id) do nothing;
