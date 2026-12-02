-- Let signed-in users reach these tables through the API. Row level security still limits rows to approved staff.
grant select, insert, update, delete on public.cars, public.drivers, public.bookings, public.expenses to authenticated;
grant select, update, delete on public.staff to authenticated;
