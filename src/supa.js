import { createClient } from '@supabase/supabase-js';

// The project URL and publishable key are public by design (they ship to every browser);
// row level security protects the data. Env vars override them, e.g. for another project.
const url = import.meta.env.VITE_SUPABASE_URL || 'https://zczeshbibkywlggzyucx.supabase.co';
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || 'sb_publishable_e0RSRnbe4Zp-L8s6gBXM-w_JgcFPx34';
export const sb = url && key ? createClient(url, key) : null;

// The app uses camelCase fields; the database uses snake_case columns.
const blank = v => (v === '' || v === undefined ? null : v);
const MAP = {
  cars: {
    to: c => ({ id: c.id, name: c.name, plate: blank(c.plate), rate: c.rate ?? 0 }),
    from: r => ({ id: r.id, name: r.name, plate: r.plate || '', rate: Number(r.rate) }),
  },
  drivers: {
    to: d => ({ id: d.id, name: d.name, phone: blank(d.phone), licence: blank(d.licence) }),
    from: r => ({ id: r.id, name: r.name, phone: r.phone || '', licence: r.licence || '' }),
  },
  bookings: {
    to: b => ({
      id: b.id, car_id: blank(b.carId), driver_id: blank(b.driverId), status: b.status || 'booked',
      customer: b.customer, phone: blank(b.phone), id_no: blank(b.idNo),
      start_date: b.start, end_date: b.end, rate: b.rate ?? 0, extra: b.extra ?? 0,
      paid: b.paid ?? 0, deposit: b.deposit ?? 0, odo_out: b.odoOut ?? null, odo_in: b.odoIn ?? null,
      notes: blank(b.notes), sample: !!b.sample, ...(b.created ? { created_at: b.created } : {}),
    }),
    from: r => ({
      id: r.id, carId: r.car_id || '', driverId: r.driver_id || '', status: r.status,
      customer: r.customer, phone: r.phone || '', idNo: r.id_no || '',
      start: r.start_date, end: r.end_date, rate: Number(r.rate), extra: Number(r.extra),
      paid: Number(r.paid), deposit: Number(r.deposit), odoOut: r.odo_out, odoIn: r.odo_in,
      notes: r.notes || '', created: r.created_at, ...(r.sample ? { sample: true } : {}),
    }),
  },
  expenses: {
    to: x => ({ id: x.id, car_id: blank(x.carId), date: x.date, category: blank(x.category), amount: x.amount ?? 0, note: blank(x.note), sample: !!x.sample }),
    from: r => ({ id: r.id, carId: r.car_id || '', date: r.date, category: r.category || 'Other', amount: Number(r.amount), note: r.note || '', ...(r.sample ? { sample: true } : {}) }),
  },
};
export const COLS = Object.keys(MAP);
export const toRow = (col, obj) => MAP[col].to(obj);

export async function loadAll() {
  const out = {};
  for (const col of COLS) {
    const { data, error } = await sb.from(col).select('*').order('created_at');
    if (error) throw error;
    out[col] = data.map(MAP[col].from);
  }
  return out;
}

export async function save(col, obj) {
  const { error } = await sb.from(col).upsert(toRow(col, obj));
  if (error) throw error;
}

export async function drop(col, id) {
  const { error } = await sb.from(col).delete().eq('id', id);
  if (error) throw error;
}

// The signed-in person's place on the staff list (null if the database setup hasn't been run).
export async function myStaff() {
  const { data: { user } } = await sb.auth.getUser();
  if (!user) return null;
  const { data, error } = await sb.from('staff').select('*').eq('user_id', user.id).maybeSingle();
  if (error) throw error;
  return data ? { ...data, email: data.email || user.email } : { email: user.email, approved: false, is_admin: false };
}

export async function listStaff() {
  const { data, error } = await sb.from('staff').select('*').order('created_at');
  if (error) throw error;
  return data;
}
export async function setApproved(userId, approved) {
  const { error } = await sb.from('staff').update({ approved }).eq('user_id', userId);
  if (error) throw error;
}
export async function removeStaff(userId) {
  const { error } = await sb.from('staff').delete().eq('user_id', userId);
  if (error) throw error;
}

// Copy records saved in this browser into Supabase (cars and drivers first, so bookings can link to them).
export async function importLocal(local) {
  const carIds = new Set(local.cars.map(c => c.id)), drvIds = new Set(local.drivers.map(d => d.id));
  const fix = (o, k, ids) => (o[k] && !ids.has(o[k]) ? { ...o, [k]: '' } : o);
  const batches = {
    cars: local.cars, drivers: local.drivers,
    bookings: local.bookings.map(b => fix(fix(b, 'carId', carIds), 'driverId', drvIds)),
    expenses: local.expenses.map(x => fix(x, 'carId', carIds)),
  };
  for (const col of COLS) {
    if (!batches[col].length) continue;
    const { error } = await sb.from(col).upsert(batches[col].map(o => toRow(col, o)));
    if (error) throw error;
  }
}
