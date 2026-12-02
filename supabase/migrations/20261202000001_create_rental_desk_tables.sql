create table public.cars (
  id text primary key default gen_random_uuid()::text,
  name text not null,
  plate text,
  rate numeric(12,2) not null default 0 check (rate >= 0),
  created_at timestamptz not null default now()
);

create table public.drivers (
  id text primary key default gen_random_uuid()::text,
  name text not null,
  phone text,
  licence text,
  created_at timestamptz not null default now()
);

create table public.bookings (
  id text primary key default gen_random_uuid()::text,
  car_id text references public.cars(id) on delete set null,
  driver_id text references public.drivers(id) on delete set null,
  status text not null default 'booked' check (status in ('booked','out','returned','cancelled')),
  customer text not null,
  phone text,
  id_no text,
  start_date date not null,
  end_date date not null,
  rate numeric(12,2) not null default 0 check (rate >= 0),
  extra numeric(12,2) not null default 0,
  paid numeric(12,2) not null default 0,
  deposit numeric(12,2) not null default 0,
  odo_out integer,
  odo_in integer,
  notes text,
  sample boolean not null default false,
  created_at timestamptz not null default now(),
  check (end_date >= start_date)
);

create table public.expenses (
  id text primary key default gen_random_uuid()::text,
  car_id text references public.cars(id) on delete set null,
  date date not null default current_date,
  category text,
  amount numeric(12,2) not null default 0,
  note text,
  sample boolean not null default false,
  created_at timestamptz not null default now()
);

create index bookings_car_id_idx on public.bookings(car_id);
create index bookings_driver_id_idx on public.bookings(driver_id);
create index bookings_dates_idx on public.bookings(start_date, end_date);
create index expenses_car_id_idx on public.expenses(car_id);

alter table public.cars enable row level security;
alter table public.drivers enable row level security;
alter table public.bookings enable row level security;
alter table public.expenses enable row level security;

-- Replaced by "Approved staff manage …" policies in 20261202000002_staff_approval_access.sql
create policy "Signed-in staff manage cars" on public.cars
  for all to authenticated using (true) with check (true);
create policy "Signed-in staff manage drivers" on public.drivers
  for all to authenticated using (true) with check (true);
create policy "Signed-in staff manage bookings" on public.bookings
  for all to authenticated using (true) with check (true);
create policy "Signed-in staff manage expenses" on public.expenses
  for all to authenticated using (true) with check (true);
