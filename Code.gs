const SHEET_DATA = 'Data';
const SHEET_R2 = 'R2';
const SHEET_ASETR2 = 'asetr2';
const SHEET_OUTLET = 'outlet';
const SHEET_PARAM = 'parameter';

function doGet() {
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    return jsonResponse({
      status: 'ok',
      data: readDataSheet(ss.getSheetByName(SHEET_DATA)),
      lookups: {
        r2: readSheetAsObjects(ss.getSheetByName(SHEET_R2)),
        asetr2: readSheetAsObjects(ss.getSheetByName(SHEET_ASETR2)),
        outlet: readSheetAsObjects(ss.getSheetByName(SHEET_OUTLET)),
        parameter: readParameterColumns(ss.getSheetByName(SHEET_PARAM)),
      }
    });
  } catch (err) {
    return jsonResponse({ status: 'error', message: err.message });
  }
}

function doPost(e) {
  const lock = LockService.getScriptLock();
  lock.tryLock(10000);

  try {
    const b = JSON.parse(e.postData.contents);
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName(SHEET_DATA);

    const noPol = normalizeNoPol(b.no_pol);
    const noMesin = normalizeText(b.no_mesin);
    const noRangka = normalizeText(b.no_rangka);

    const duplicate = findDuplicateData(sheet, { noPol, noMesin, noRangka });
    if (duplicate) {
      return jsonResponse({
        status: 'duplicate',
        message:
          'Data sudah digunakan oleh outlet ' + (duplicate.outlet || '-') +
          '. (No. Polisi/No. Mesin/No. Rangka) ' +
          'No. Polisi: ' + (duplicate.no_pol || '-') +
          ', No. Mesin: ' + (duplicate.no_mesin || '-') +
          ', No. Rangka: ' + (duplicate.no_rangka || '-') + '.'
      });
    }

    const lastRow = sheet.getLastRow();
    const nextNo = lastRow >= 1 ? lastRow : 1;
    const nowStr = Utilities.formatDate(new Date(), 'Asia/Jakarta', 'yyyy-MM-dd HH:mm:ss');

    // Urutan kolom A sampai U (21 kolom) - U ditambahkan di akhir agar data lama tetap kompatibel
    sheet.appendRow([
      nowStr,                              // A: tanggal_update
      nextNo,                              // B: No.
      b.area || '',                        // C: area
      b.outlet || '',                      // D: outlet
      b.no_aset || '',                     // E: no_aset
      noPol,                               // F: no_pol
      b.merk_tipe || '',                   // G: merk_tipe
      b.tahun || '',                       // H: tahun
      noRangka,                            // I: no_rangka
      noMesin,                             // J: no_mesin
      b.lokasi_aktual || '',               // K: lokasi_aktual
      b.pic_user || '',                    // L: pic_user
      b.jab_user || '',                    // M: jab_user
      b.status_kepemilikan || '',          // N: status_kepemilikan
      b.status_penggunaan || '',           // O: status_penggunaan
      b.kondisi_fisik || '',               // P: kondisi_fisik
      b.status_stnk || '',                 // Q: status_stnk
      b.tgl_jt_pajak || '',                // R: tgl_jt_pajak
      b.status_bpkb || '',                 // S: status_bpkb
      b.kesesuaian_data_fisik || '',       // T: kesesuaian data-fisik
      b.frekuensi_utilisasi || ''          // U: frekuensi_utilisasi (hari/bulan)
    ]);

    return jsonResponse({ status: 'saved', no: nextNo });
  } catch (err) {
    return jsonResponse({ status: 'error', message: err.message });
  } finally {
    lock.releaseLock();
  }
}

function findDuplicateData(sheet, input) {
  if (!sheet) return null;
  const rows = sheet.getDataRange().getValues();
  if (rows.length <= 1) return null;

  for (let i = 1; i < rows.length; i++) {
    const r = rows[i];
    const row = {
      no_pol: normalizeNoPol(r[5]),
      no_mesin: normalizeText(r[9]),
      no_rangka: normalizeText(r[8]),
      outlet: r[3] || ''
    };

    const samePol = input.noPol && row.no_pol && normalizeNoPolKey(input.noPol) === normalizeNoPolKey(row.no_pol);
    const sameMesin = input.noMesin && row.no_mesin && input.noMesin === row.no_mesin;
    const sameRangka = input.noRangka && row.no_rangka && input.noRangka === row.no_rangka;

    if (samePol || sameMesin || sameRangka) {
      return row;
    }
  }

  return null;
}

function normalizeText(value) {
  return String(value || '').trim().toUpperCase();
}

function normalizeNoPol(value) {
  const raw = normalizeText(value).replace(/[^A-Z0-9]/g, '');
  let letters1 = '';
  let digits = '';
  let letters2 = '';
  let i = 0;

  while (i < raw.length && /[A-Z]/.test(raw[i]) && letters1.length < 2 && digits.length === 0) {
    letters1 += raw[i++];
  }
  while (i < raw.length && /[0-9]/.test(raw[i]) && digits.length < 4) {
    digits += raw[i++];
  }
  while (i < raw.length && /[A-Z]/.test(raw[i]) && letters2.length < 3) {
    letters2 += raw[i++];
  }

  let out = letters1;
  if (digits.length > 0) out += (out ? '-' : '') + digits;
  if (letters2.length > 0) out += '-' + letters2;
  if (!digits.length && !letters2.length && raw.length > letters1.length) {
    return raw;
  }
  return out || normalizeText(value);
}

function normalizeNoPolKey(value) {
  return normalizeText(value).replace(/[^A-Z0-9]/g, '');
}

function readDataSheet(sheet) {
  if (!sheet) return [];
  const rows = sheet.getDataRange().getValues();
  if (rows.length <= 1) return [];
  return rows.slice(1).map((r) => ({
    tanggal_update: r[0],
    no: r[1],
    area: r[2],
    outlet: r[3],
    no_aset: r[4],
    no_pol: normalizeNoPol(r[5]),
    merk_tipe: r[6],
    tahun: r[7],
    no_rangka: normalizeText(r[8]),
    no_mesin: normalizeText(r[9]),
    lokasi_aktual: r[10],
    pic_user: r[11],
    jab_user: r[12],
    status_kepemilikan: r[13],
    status_penggunaan: r[14],
    kondisi_fisik: r[15],
    status_stnk: r[16],
    tgl_jt_pajak: r[17],
    status_bpkb: r[18],
    kesesuaian_data_fisik: r[19],
    frekuensi_utilisasi: r[20] ?? '',
  }));
}

function readSheetAsObjects(sheet) {
  if (!sheet) return [];
  const rows = sheet.getDataRange().getDisplayValues();
  if (rows.length <= 1) return [];
  const headers = rows[0].map((h) => String(h).trim().toLowerCase());
  return rows.slice(1).map((row) => {
    const obj = {};
    headers.forEach((h, i) => { if (h) obj[h] = row[i]; });
    return obj;
  });
}

function readParameterColumns(sheet) {
  if (!sheet) return {};
  const rows = sheet.getDataRange().getDisplayValues();
  if (rows.length <= 1) return {};
  const headers = rows[0].map((h) => String(h).trim().toLowerCase());
  const result = {};
  headers.forEach((h, colIdx) => {
    if (!h) return;
    result[h] = rows.slice(1)
      .map((r) => String(r[colIdx] || '').trim())
      .filter((v) => v !== '' && v.toLowerCase() !== 'date');
  });
  return result;
}

function jsonResponse(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
