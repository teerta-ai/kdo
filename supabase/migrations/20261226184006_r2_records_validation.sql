-- Normalisasi dan validasi server-side sebelum INSERT.
create or replace function private.r2_records_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_outlet_id bigint;
  v_claims jsonb;
begin
  -- Rapikan teks bebas (case dipertahankan untuk nama/area/outlet).
  new.area := btrim(coalesce(new.area, ''));
  new.outlet := btrim(coalesce(new.outlet, ''));
  new.merk_tipe := btrim(coalesce(new.merk_tipe, ''));
  new.lokasi_aktual := btrim(coalesce(new.lokasi_aktual, ''));
  new.pic_user := btrim(coalesce(new.pic_user, ''));
  new.jab_user := btrim(coalesce(new.jab_user, ''));
  new.status_kepemilikan := btrim(coalesce(new.status_kepemilikan, ''));
  new.status_penggunaan := btrim(coalesce(new.status_penggunaan, ''));
  new.kondisi_fisik := btrim(coalesce(new.kondisi_fisik, ''));
  new.status_stnk := btrim(coalesce(new.status_stnk, ''));
  new.status_bpkb := btrim(coalesce(new.status_bpkb, ''));
  new.kesesuaian_data_fisik := btrim(coalesce(new.kesesuaian_data_fisik, ''));

  -- Normalisasi identitas kendaraan/aset.
  new.no_pol := private.format_no_pol(new.no_pol);
  new.no_mesin := private.normalize_text(new.no_mesin);
  new.no_rangka := private.normalize_text(new.no_rangka);
  new.no_aset := private.format_no_aset(new.no_aset);

  if new.no_pol !~ '^[A-Z]{1,2}-[0-9]{1,4}-[A-Z]{1,3}$' then
    raise exception using
      errcode = '23514',
      message = 'Format No. Polisi tidak valid. Contoh: BL-1234-AB atau BL-1234-ABC.';
  end if;

  if new.no_aset !~ '^ASSET[0-9]{15}$' then
    raise exception using
      errcode = '23514',
      message = 'Format No. Aset harus 20 karakter diawali ASSET (contoh: ASSET150311111607057) atau cukup 15 digit angka.';
  end if;

  if new.no_mesin = '' then
    raise exception using errcode = '23514', message = 'No. Mesin wajib diisi.';
  end if;

  if new.no_rangka = '' then
    raise exception using errcode = '23514', message = 'No. Rangka wajib diisi.';
  end if;

  if new.area = '' or new.outlet = '' then
    raise exception using errcode = '23514', message = 'Area dan Outlet wajib dipilih.';
  end if;

  select o.id
    into v_outlet_id
    from public.outlets o
   where o.area = new.area
     and o.outlet = new.outlet;

  if v_outlet_id is null then
    raise exception using
      errcode = '23503',
      message = format('Outlet %s tidak ditemukan pada area %s.', new.outlet, new.area);
  end if;

  new.outlet_id := v_outlet_id;

  -- Waktu dan audit selalu ditentukan server.
  new.tanggal_update := now();
  new.created_at := now();
  v_claims := nullif(current_setting('request.jwt.claims', true), '')::jsonb;
  new.created_by := nullif(
    coalesce(v_claims ->> 'sub', current_setting('request.jwt.claim.sub', true)),
    ''
  )::uuid;
  new.created_via := coalesce(
    nullif(coalesce(v_claims ->> 'role', current_setting('request.jwt.claim.role', true)), ''),
    'web'
  );

  return new;
end;
$$;

revoke all on function private.r2_records_before_insert() from public, anon, authenticated;

create trigger r2_records_before_insert
before insert on public.r2_records
for each row
execute function private.r2_records_before_insert();
