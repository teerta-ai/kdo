-- RLS: baca publik, tambah data lewat anon/authenticated, tanpa UPDATE/DELETE.
alter table public.outlets enable row level security;
alter table public.r2_master enable row level security;
alter table public.assets_r2 enable row level security;
alter table public.parameter_options enable row level security;
alter table public.r2_records enable row level security;

revoke all on table public.outlets, public.r2_master, public.assets_r2, public.parameter_options, public.r2_records
  from public, anon, authenticated;
revoke all on all sequences in schema public from public, anon, authenticated;

grant usage on schema public to anon, authenticated;

grant select on table public.outlets, public.r2_master, public.assets_r2, public.parameter_options, public.r2_records
  to anon, authenticated;

grant usage, select on sequence public.r2_records_id_seq to anon, authenticated;

-- Hanya 19 kolom payload yang boleh diisi klien; kolom audit/relasi diisi server.
grant insert (
  area, outlet, no_aset, no_pol, merk_tipe, tahun, no_rangka, no_mesin,
  lokasi_aktual, pic_user, jab_user, status_kepemilikan, status_penggunaan,
  kondisi_fisik, frekuensi_utilisasi, status_stnk, tgl_jt_pajak, status_bpkb,
  kesesuaian_data_fisik
) on table public.r2_records to anon, authenticated;

create policy outlets_select_public
  on public.outlets for select
  to anon, authenticated
  using (true);

create policy r2_master_select_public
  on public.r2_master for select
  to anon, authenticated
  using (true);

create policy assets_r2_select_public
  on public.assets_r2 for select
  to anon, authenticated
  using (true);

create policy parameter_options_select_public
  on public.parameter_options for select
  to anon, authenticated
  using (true);

create policy r2_records_select_public
  on public.r2_records for select
  to anon, authenticated
  using (true);

create policy r2_records_insert_public
  on public.r2_records for insert
  to anon, authenticated
  with check (true);
