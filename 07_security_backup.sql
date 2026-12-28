-- ============================================================================
-- 07_security_backup.sql
-- Minimal 3 Peran/User dengan Hak Akses Berbeda (Least Privilege)
-- serta Prosedur Backup dan Uji Restore
-- ============================================================================

USE rs_klinik_sentosa;

-- ============================================================================
-- BAGIAN A: MANAJEMEN PENGGUNA DAN HAK AKSES (GRANT / REVOKE)
-- ============================================================================

-- Hapus user jika sudah ada (untuk re-run yang bersih)
DROP USER IF EXISTS 'dokter_user'@'localhost';
DROP USER IF EXISTS 'apoteker_user'@'localhost';
DROP USER IF EXISTS 'kasir_user'@'localhost';
DROP USER IF EXISTS 'admin_rs'@'localhost';

-- 1. User Admin RS (Akses penuh pada database rs_klinik_sentosa)
CREATE USER 'admin_rs'@'localhost' IDENTIFIED BY 'AdminRS#2026!';
GRANT ALL PRIVILEGES ON rs_klinik_sentosa.* TO 'admin_rs'@'localhost';

-- 2. User Dokter (Hanya boleh melihat pasien, jadwal, tindakan, dan memperbarui diagnosis/resep; TIDAK boleh menghapus pasien atau mengubah tagihan)
CREATE USER 'dokter_user'@'localhost' IDENTIFIED BY 'DokterRS#2026!';
GRANT SELECT ON rs_klinik_sentosa.pasien TO 'dokter_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.poliklinik TO 'dokter_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.jadwal_praktik TO 'dokter_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.tindakan_medis TO 'dokter_user'@'localhost';
GRANT SELECT, UPDATE (diagnosis_utama, status_kunjungan) ON rs_klinik_sentosa.kunjungan TO 'dokter_user'@'localhost';
GRANT SELECT, INSERT ON rs_klinik_sentosa.kunjungan_tindakan TO 'dokter_user'@'localhost';
GRANT SELECT, INSERT ON rs_klinik_sentosa.resep TO 'dokter_user'@'localhost';
GRANT SELECT, INSERT ON rs_klinik_sentosa.detail_resep TO 'dokter_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.v_ringkasan_kunjungan_pasien TO 'dokter_user'@'localhost';

-- 3. User Apoteker (Hanya mengelola obat, resep, detail_resep, dan melihat view stok kritis)
CREATE USER 'apoteker_user'@'localhost' IDENTIFIED BY 'ApotekRS#2026!';
GRANT SELECT, INSERT, UPDATE ON rs_klinik_sentosa.obat TO 'apoteker_user'@'localhost';
GRANT SELECT, UPDATE (status_tebus, catatan_apoteker) ON rs_klinik_sentosa.resep TO 'apoteker_user'@'localhost';
GRANT SELECT, INSERT, UPDATE ON rs_klinik_sentosa.detail_resep TO 'apoteker_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.v_stok_obat_kritis TO 'apoteker_user'@'localhost';

-- 4. User Kasir (Hanya mengelola pembayaran tagihan dan membaca ringkasan kunjungan)
CREATE USER 'kasir_user'@'localhost' IDENTIFIED BY 'KasirRS#2026!';
GRANT SELECT ON rs_klinik_sentosa.pasien TO 'kasir_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.kunjungan TO 'kasir_user'@'localhost';
GRANT SELECT, INSERT, UPDATE (metode_pembayaran, status_pembayaran, tanggal_tagihan) ON rs_klinik_sentosa.tagihan TO 'kasir_user'@'localhost';
GRANT EXECUTE ON PROCEDURE rs_klinik_sentosa.sp_hitung_dan_terbitkan_tagihan TO 'kasir_user'@'localhost';
GRANT SELECT ON rs_klinik_sentosa.v_laporan_pendapatan_poli TO 'kasir_user'@'localhost';

-- Contoh REVOKE: Mencabut hak INSERT pada detail_resep dari dokter_user jika kebijakan mewajibkan hanya apoteker yang mengisi detail fisik obat
-- REVOKE INSERT ON rs_klinik_sentosa.detail_resep FROM 'dokter_user'@'localhost';

FLUSH PRIVILEGES;

-- Verifikasi hak akses masing-masing user
SHOW GRANTS FOR 'dokter_user'@'localhost';
SHOW GRANTS FOR 'apoteker_user'@'localhost';
SHOW GRANTS FOR 'kasir_user'@'localhost';


-- ============================================================================
-- BAGIAN B: PROSEDUR BACKUP DAN UJI RESTORE (JALANKAN DI TERMINAL / CMD)
-- ============================================================================
/*
1. BACKUP FULL DATABASE (termasuk routines/stored procedure & trigger):
   mysqldump -u root -p --routines --triggers --single-transaction rs_klinik_sentosa > backup_rs_klinik_20261221.sql

2. SIMULASI KERUSAKAN / PENGHAPUSAN TABEL ATAU DATABASE:
   mysql -u root -p -e "DROP DATABASE IF EXISTS rs_klinik_sentosa_test;"
   mysql -u root -p -e "CREATE DATABASE rs_klinik_sentosa_test;"

3. UJI RESTORE KE DATABASE PENGUJIAN:
   mysql -u root -p rs_klinik_sentosa_test < backup_rs_klinik_20261221.sql

4. VERIFIKASI HASIL RESTORE:
   mysql -u root -p -e "USE rs_klinik_sentosa_test; SHOW TABLES; SELECT COUNT(*) AS total_pasien FROM pasien; SELECT COUNT(*) AS total_kunjungan FROM kunjungan;"
*/
