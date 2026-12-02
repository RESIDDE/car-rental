-- Staff approval: anyone can sign up, but only approved staff can see or change data.
-- The very first account to sign up becomes the approved admin.

create table public.staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  approved boolean not null default false,
  is_admin boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.staff enable row level security;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare first_user boolean;
begin
  lock table public.staff in share row exclusive mode;
  select not exists (select 1 from public.staff) into first_user;
  insert into public.staff (user_id, email, approved, is_admin)
  values (new.id, new.email, first_user, first_user);
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.staff where user_id = (select auth.uid()) and approved);
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.staff where user_id = (select auth.uid()) and approved and is_admin);
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.is_staff() from public, anon;
revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_staff() to authenticated;
grant execute on function public.is_admin() to authenticated;

-- staff list: you see your own row; admins see and manage everyone else
create policy "See own staff row or all if admin" on public.staff
  for select to authenticated using (user_id = (select auth.uid()) or (select public.is_admin()));
create policy "Admins approve others" on public.staff
  for update to authenticated using ((select public.is_admin()) and user_id <> (select auth.uid()))
  with check ((select public.is_admin()) and user_id <> (select auth.uid()));
create policy "Admins remove others" on public.staff
  for delete to authenticated using ((select public.is_admin()) and user_id <> (select auth.uid()));

-- business tables: approved staff only (replaces "any signed-in user")
drop policy if exists "Signed-in staff manage cars" on public.cars;
drop policy if exists "Signed-in staff manage drivers" on public.drivers;
drop policy if exists "Signed-in staff manage bookings" on public.bookings;
drop policy if exists "Signed-in staff manage expenses" on public.expenses;
create policy "Approved staff manage cars" on public.cars
  for all to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
create policy "Approved staff manage drivers" on public.drivers
  for all to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
create policy "Approved staff manage bookings" on public.bookings
  for all to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
create policy "Approved staff manage expenses" on public.expenses
  for all to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
