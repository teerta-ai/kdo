# AGENTS.md

Aplikasi Web Telegram satu file ("Inventaris Kendaraan Roda 2") untuk pendataan aset kendaraan roda dua. Seluruh kode frontend ada di `index.html` (HTML, CSS, dan JS vanilla inline) tanpa build step, package manager, maupun test suite. Backend utama adalah Supabase (PostgreSQL + PostgREST) dengan RLS; Google Apps Script (`SCRIPT_URL`) hanya dipertahankan sebagai fallback sementara.

## Deploy / verifikasi
- Situs statis GitHub Pages dengan domain kustom `kdo.kanto.my.id`; `CNAME` wajib ada untuk domain tersebut — jangan dihapus atau diubah.
- Edit `index.html` langsung, lalu uji di browser atau Telegram Web App. Tidak ada perintah lint/typecheck/test.
- Vendor `supabase-js` ada di `vendor/supabase.min.js` (v2.121.0, lisensi MIT di `vendor/supabase.LICENSE.txt`) dan dimuat lewat `<script src="vendor/supabase.min.js">` sebelum skrip inline. Jangan memuat SDK dari CDN.
- Hanya `SUPABASE_URL` + publishable/anon key yang boleh ada di frontend. **Jangan pernah** menaruh `service_role`/secret key di repo, HTML, atau chat.
- `SCRIPT_URL` lama tetap ada untuk fallback `index.html?backend=gas` selama masa tenggang rekonsiliasi. Jangan menghapus form/listener `saveRecord` fallback GAS sebelum cutover dinyatakan selesai.
- Peluncuran lokal cepat: sajikan folder repo lewat HTTP statis (bukan `file://`) agar SDK vendor dan request jaringan berfungsi.

## Backend Supabase
- Project URL `https://pxajgyhdjfsajpvpeuxv.supabase.co`; publishable key tertanam di `SUPABASE_PUBLISHABLE_KEY`.
- Skema target dan migrasi ada di `supabase/migrations/` (urut nama file):
  - helper `private.normalize_text`, `private.format_no_pol`, `private.format_no_aset` — meniru normalisasi JS frontend;
  - lookup: `outlets` (`id`, `area`, `outlet`), `r2_master` (PK `no_pol`, `merk_tipe`, `tahun`, `no_rangka`, `no_mesin`), `assets_r2` (`no_aset`, `outlet_id` FK ke `outlets`, `nama_aset`), `parameter_options` (`list_key`, `value`, `sort_order`);
  - data: `r2_records` menyimpan kolom payload + `outlet_id`, `legacy_no`, `tanggal_update`, `created_at`, `created_by`, `created_via`;
  - trigger `private.r2_records_before_insert` (SECURITY DEFINER, `search_path=''`) menormalisasi/validasi, me-resolve `outlet_id` dari `(area, outlet)`, dan mengisi kolom audit;
  - RLS aktif di semua tabel: `SELECT` publik untuk anon/authenticated; `INSERT` hanya kolom payload pada `r2_records` (via column grant + policy); tidak ada `UPDATE`/`DELETE` untuk anon.
- Duplikat dicegah constraint unik `no_pol`, `no_mesin`, `no_rangka` (kode Postgres `23505`). Frontend memetakan error ini menjadi laporan duplikat berbahasa Indonesia berisi outlet pemilik data.
- Data lookup (`outlets`, `r2_master`, `assets_r2`, `parameter_options`) berasal dari snapshot Apps Script dan sudah di-seed ke Supabase. Snapshot mentah berisi data pribadi dan **tidak boleh** di-commit; jangan menaruh file seed/snapshot di repo.
- Terapkan perubahan skema baru lewat file migrasi di `supabase/migrations/` (MCP `apply_migration`), jangan edit langsung di dashboard tanpa menyimpan migrasinya.

## Kontrak data frontend
- Key payload snake_case: `area, outlet, no_aset, no_pol, merk_tipe, tahun, no_rangka, no_mesin, lokasi_aktual, pic_user, jab_user, status_kepemilikan, status_penggunaan, kondisi_fisik, frekuensi_utilisasi, status_stnk, tgl_jt_pajak, status_bpkb, kesesuaian_data_fisik`.
- Adapter Supabase (`fetchInitialDataSupabase`, `saveRecordSupabase`) memetakan respons menjadi bentuk yang sama dengan kontrak GAS: `{ status:'ok', data:[...], lookups:{ r2, asetr2, outlet, parameter } }`.
  - `data` item: `{ no, tanggal_update, area, outlet, no_aset, no_pol, merk_tipe, tahun, no_rangka, no_mesin, lokasi_aktual, pic_user, jab_user, status_kepemilikan, status_penggunaan, kondisi_fisik, frekuensi_utilisasi, status_stnk, tgl_jt_pajak, status_bpkb, kesesuaian_data_fisik }`.
  - `lookups.asetr2` item: `{ no_aset, outlet, area, "nama aset" }` (join `outlets`).
  - `lookups.outlet` item: `{ area, outlet }`.
  - `lookups.parameter` dipetakan per `list_key` (`status_kepemilikan`, `status_penggunaan`, `kondisi_fisik`, `status_stnk`, `status_bpkb`, `kesesuaian data-fisik`, `merk_tipe`, `cub`, `sport`, `trail`, dll.).
- Pembacaan memakai pagination `.range()` 1000 baris per halaman agar seluruh data terambil.
- Simpan dianggap berhasil jika status `saved`, `ok`, atau `success`; nomor urut diambil dari `no ?? row ?? id`. Kegagalan memakai `message` bila ada. Setelah simpan berhasil, form di-reset dan `loadInitialData()` mengambil ulang lookup serta data dari backend aktif.
- Fallback GAS (`?backend=gas`) memakai `POST SCRIPT_URL` dengan body string JSON dan header `Content-Type: text/plain;charset=utf-8` (request sederhana untuk menghindari preflight CORS). Jangan mengubahnya ke `application/json`. Kontrak lama: `GET` mengembalikan `{ status:'ok', lookups, data }`; item `lookups.asetr2` berbentuk `{ no_aset, outlet, area, "nama aset" }` dan item `lookups.outlet` berbentuk `{ area, outlet }`.

## Konvensi frontend
- Semua label UI, validasi, status, dan pesan error berbahasa Indonesia; pertahankan bahasa Indonesia untuk teks baru.
- Normalizer bersama harus konsisten antara simpan, cek duplikat, lookup, dan trigger DB: `no_pol` melalui `formatNoPol` (huruf besar, pola validasi `^[A-Z]{1,2}-\d{1,4}-[A-Z]{1,3}$`); `no_mesin` dan `no_rangka` dijadikan huruf besar lewat `normalizeText`; `no_aset` menerima 15 digit (otomatis diberi awalan `ASSET`) atau 20 karakter penuh, dengan pola validasi `^ASSET\d{15}$`.
- Submit menolak duplikat (`no_pol`, `no_mesin`, atau `no_rangka` yang sudah ada di `savedRecords` setelah dinormalisasi) dan menampilkan outlet/area pemilik data tersebut.
- Saat mengetik `no_pol`, `merk_tipe`, `tahun`, `no_rangka`, dan `no_mesin` terisi otomatis dari `lookups.r2`; jika `no_pol` tidak ditemukan di lookup, keempat field tersebut dikosongkan. Pemilihan `area` mengalirkan pilihan `outlet` dan datalist `lokasi_aktual`. Saran autocomplete `no_aset` berasal dari `lookups.asetr2` yang difilter persis berdasarkan `outlet` terpilih dan tidak ditampilkan sebelum outlet dipilih.
- `renderRekapSummary` mengagregasi `savedRecords` per area, jenis motor hasil klasifikasi `merk_tipe` via `lookups.parameter` (`Cub`/`Sport`/`Trail`, plus `Lainnya` hanya jika ada), dan `status_penggunaan`; kolom status yang totalnya nol disembunyikan.
- SDK Telegram WebApp dimuat dari telegram.org tetapi opsional: semua pemanggilan memakai optional chaining (`tg?.showAlert`, dll.), sehingga halaman harus tetap berfungsi sebagai web biasa. Warna tema memakai variabel CSS `--tg-theme-*` dengan fallback terang.
- Jangan mengubah `DEFAULT_BACKEND = 'supabase'` kembali ke `gas` kecuali untuk rollback darurat.
