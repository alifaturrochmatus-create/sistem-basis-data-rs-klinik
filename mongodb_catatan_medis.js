// ============================================================================
// mongodb_catatan_medis.js
// Komponen NoSQL (MongoDB) untuk Catatan Medis Semi-Terstruktur
// Jalankan melalui: mongosh < nosql/mongodb_catatan_medis.js
// ============================================================================

use("rs_klinik_nosql");

// Bersihkan koleksi jika sudah ada agar pengujian idempotent
db.catatan_medis.drop();

// 1. CREATE: Insert 10 dokumen catatan medis semi-terstruktur (terhubung via id_kunjungan & no_rm dari MySQL)
db.catatan_medis.insertMany([
  {
    id_kunjungan: 1,
    no_rm: "RM-2026-0001",
    nama_pasien: "Ahmad Fauzi",
    poliklinik: "Poliklinik Umum",
    dokter: "dr. Siti Rahmawati",
    tanggal_periksa: ISODate("2026-12-01T08:30:00Z"),
    tanda_vital: { tekanan_darah: "110/70", suhu_c: 38.2, nadi_bpm: 88, berat_kg: 68 },
    gejala: ["demam", "sakit kepala", "lemas"],
    catatan_klinis: "Pasien tampak lemah, faring sedikit hiperemis. Dianjurkan istirahat cukup.",
    alergi_tercatat: ["udang"]
  },
  {
    id_kunjungan: 2,
    no_rm: "RM-2026-0002",
    nama_pasien: "Siti Nurhaliza",
    poliklinik: "Poliklinik Penyakit Dalam",
    dokter: "dr. Hendra Wijaya, Sp.PD",
    tanggal_periksa: ISODate("2026-12-01T09:15:00Z"),
    tanda_vital: { tekanan_darah: "120/80", suhu_c: 36.7, nadi_bpm: 78 },
    gejala: ["nyeri ulu hati", "mual", "perut kembung"],
    catatan_klinis: "Nyeri tekan epigastrium (+). Edukasi pola makan teratur dan hindari makanan pedas/asam.",
    pantangan_makanan: ["kopi", "makanan pedas", "asam"]
  },
  {
    id_kunjungan: 3,
    no_rm: "RM-2026-0003",
    nama_pasien: "Eko Prasetyo",
    poliklinik: "Poliklinik Jantung",
    dokter: "dr. Agus Pratama, Sp.JP",
    tanggal_periksa: ISODate("2026-12-02T08:45:00Z"),
    tanda_vital: { tekanan_darah: "145/95", suhu_c: 36.5, nadi_bpm: 96 },
    gejala: ["dada berdebar", "mudah lelah"],
    hasil_ekg: { irama: "Sinus Tachycardia", gelombang_st: "Normal", kesimpulan: "Tidak ada tanda iskemia akut" },
    lampiran_file: [{ jenis: "PDF_EKG", nama_file: "ekg_rm0003_20261202.pdf" }]
  },
  {
    id_kunjungan: 4,
    no_rm: "RM-2026-0004",
    nama_pasien: "Nadia Kartika",
    poliklinik: "Poliklinik Gigi & Mulut",
    dokter: "drg. Maya Lestari",
    tanggal_periksa: ISODate("2026-12-02T10:30:00Z"),
    tanda_vital: { tekanan_darah: "115/75", suhu_c: 36.6 },
    gejala: ["ngilu saat minum dingin", "nyeri gigi geraham kanan"],
    odontogram: { gigi_bermasalah: "46", kondisi: "Karies media", bahan_tambal: "Resin Komposit A2" }
  },
  {
    id_kunjungan: 5,
    no_rm: "RM-2026-0005",
    nama_pasien: "Slamet Riyadi",
    poliklinik: "Poliklinik Penyakit Dalam",
    dokter: "dr. Hendra Wijaya, Sp.PD",
    tanggal_periksa: ISODate("2026-12-03T09:00:00Z"),
    tanda_vital: { tekanan_darah: "130/85", suhu_c: 36.8, berat_kg: 76 },
    gejala: ["sering haus", "sering buang air kecil malam hari"],
    hasil_lab: { gds_mg_dl: 215, hba1c_persen: 7.8 },
    catatan_klinis: "Pasien rutin minum Metformin, perlu penyesuaian diet rendah gula."
  },
  {
    id_kunjungan: 6,
    no_rm: "RM-2026-0006",
    nama_pasien: "Wulan Dari",
    poliklinik: "Poliklinik Kebidanan & Kandungan",
    dokter: "dr. Bambang Suryo, Sp.OG",
    tanggal_periksa: ISODate("2026-12-03T14:20:00Z"),
    tanda_vital: { tekanan_darah: "110/70", berat_kg: 62 },
    gejala: ["kontrol kehamilan rutin"],
    hasil_usg: { usia_kehamilan_minggu: 20, djj_bpm: 148, letak_plasenta: "Fundus", taksiran_berat_janin_g: 320 },
    lampiran_file: [{ jenis: "USG_IMAGE", nama_file: "usg_rm0006_w20.png" }]
  },
  {
    id_kunjungan: 7,
    no_rm: "RM-2026-0007",
    nama_pasien: "Rafi Akbar",
    poliklinik: "Poliklinik Anak",
    dokter: "dr. Budi Santoso, Sp.A",
    tanggal_periksa: ISODate("2026-12-04T09:30:00Z"),
    tanda_vital: { suhu_c: 37.9, nadi_bpm: 105, berat_kg: 24, tinggi_cm: 122 },
    gejala: ["batuk berdahak", "napas berbunyi mengi"],
    catatan_klinis: "Ronki basah halus (+/+), dilakukan nebulizer 15 menit. Sesak berkurang pasca terapi."
  },
  {
    id_kunjungan: 8,
    no_rm: "RM-2026-0008",
    nama_pasien: "Sri Wahyuni",
    poliklinik: "Poliklinik Jantung",
    dokter: "dr. Agus Pratama, Sp.JP",
    tanggal_periksa: ISODate("2026-12-05T08:20:00Z"),
    tanda_vital: { tekanan_darah: "160/100", suhu_c: 36.4, nadi_bpm: 84 },
    gejala: ["pusing berputar", "tengkuk terasa berat"],
    hasil_ekg: { irama: "Sinus Rhythm", kesimpulan: "LVH ringan" }
  },
  {
    id_kunjungan: 9,
    no_rm: "RM-2026-0009",
    nama_pasien: "Bagus Setiawan",
    poliklinik: "Poliklinik Mata",
    dokter: "dr. Rina Kusuma, Sp.M",
    tanggal_periksa: ISODate("2026-12-05T13:45:00Z"),
    tanda_vital: { tekanan_darah: "120/80" },
    gejala: ["mata merah", "keluar kotoran mata", "perih"],
    pemeriksaan_mata: { visus_od: "6/6", visus_os: "6/6", sekret: "Mukopurulen" }
  },
  {
    id_kunjungan: 10,
    no_rm: "RM-2026-0010",
    nama_pasien: "Intan Permatasari",
    poliklinik: "Poliklinik Kulit & Kelamin",
    dokter: "dr. Dewi Anggraini, Sp.KK",
    tanggal_periksa: ISODate("2026-12-06T09:50:00Z"),
    tanda_vital: { suhu_c: 36.6 },
    gejala: ["ruam kemerahan di lengan", "gatal hebat"],
    catatan_klinis: "Diduga reaksi alergi terhadap deterjen baru. Disarankan ganti deterjen hipoalergenik."
  }
]);

// 2. READ: Mencari catatan medis pasien dengan gejala tertentu atau hasil lab tertentu
print("=== READ: Catatan medis Poliklinik Jantung ===");
printjson(db.catatan_medis.find({ poliklinik: "Poliklinik Jantung" }).toArray());

print("=== READ: Pasien dengan gejala demam atau batuk ===");
printjson(db.catatan_medis.find({ gejala: { $in: ["demam", "batuk berdahak"] } }, { no_rm: 1, nama_pasien: 1, gejala: 1 }).toArray());

// 3. UPDATE: Menambahkan catatan tindak lanjut dan gejala baru pada kunjungan #1
db.catatan_medis.updateOne(
  { id_kunjungan: 1 },
  {
    $set: { status_follow_up: "Sembuh setelah 3 hari" },
    $push: { gejala: "batuk ringan" }
  }
);

// 4. DELETE: Contoh menghapus satu dokumen uji sementara (lalu tidak mengganggu 10 data utama)
db.catatan_medis.insertOne({ id_kunjungan: 999, no_rm: "RM-TEST", nama_pasien: "Uji Hapus", gejala: ["tes"] });
db.catatan_medis.deleteOne({ id_kunjungan: 999 });

// 5. AGGREGATION PIPELINE 1: Menghitung jumlah catatan medis per poliklinik
print("=== AGGREGATION 1: Jumlah Catatan per Poliklinik ===");
printjson(db.catatan_medis.aggregate([
  { $group: { _id: "$poliklinik", total_catatan: { $sum: 1 } } },
  { $sort: { total_catatan: -1 } }
]).toArray());

// 6. AGGREGATION PIPELINE 2: Analisis gejala paling sering muncul ($unwind + $group)
print("=== AGGREGATION 2: Top Gejala Pasien ===");
printjson(db.catatan_medis.aggregate([
  { $unwind: "$gejala" },
  { $group: { _id: "$gejala", frekuensi: { $sum: 1 } } },
  { $sort: { frekuensi: -1 } },
  { $limit: 5 }
]).toArray());
