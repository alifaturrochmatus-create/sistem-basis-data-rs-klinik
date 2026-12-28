-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1
-- Generation Time: Dec 28, 2026 at 04:19 AM
-- Server version: 10.4.32-MariaDB
-- PHP Version: 8.1.25

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `rs_klinik_sentosa`
--

DELIMITER $$
--
-- Procedures
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_buat_kunjungan_baru` (IN `p_id_pasien` INT, IN `p_id_dokter` INT, IN `p_id_jadwal` INT, IN `p_keluhan` TEXT, OUT `p_id_kunjungan_baru` INT, OUT `p_pesan` VARCHAR(200))   BEGIN
    DECLARE v_kuota INT DEFAULT 0;
    DECLARE v_jumlah_hari_ini INT DEFAULT 0;
    DECLARE v_no_antrean VARCHAR(15);

    -- Validasi jadwal milik dokter yang sesuai dan aktif
    IF NOT EXISTS (
        SELECT 1 FROM jadwal_praktik
        WHERE id_jadwal = p_id_jadwal AND id_dokter = p_id_dokter AND status_aktif = TRUE
    ) THEN
        SET p_id_kunjungan_baru = NULL;
        SET p_pesan = 'GAGAL: Jadwal praktik tidak valid atau tidak aktif untuk dokter tersebut.';
    ELSE
        -- Ambil kuota harian poliklinik
        SELECT poli.kuota_harian INTO v_kuota
        FROM dokter d
        INNER JOIN poliklinik poli ON d.id_poliklinik = poli.id_poliklinik
        WHERE d.id_dokter = p_id_dokter;

        -- Hitung kunjungan dokter pada hari ini
        SELECT COUNT(*) INTO v_jumlah_hari_ini
        FROM kunjungan
        WHERE id_dokter = p_id_dokter
          AND DATE(tanggal_kunjungan) = CURDATE()
          AND status_kunjungan <> 'BATAL';

        IF v_jumlah_hari_ini >= v_kuota THEN
            SET p_id_kunjungan_baru = NULL;
            SET p_pesan = 'GAGAL: Kuota harian poliklinik sudah penuh.';
        ELSE
            SET v_no_antrean = CONCAT('A-', LPAD(v_jumlah_hari_ini + 1, 3, '0'));
            INSERT INTO kunjungan (no_antrean, id_pasien, id_dokter, id_jadwal, keluhan_utama, status_kunjungan)
            VALUES (v_no_antrean, p_id_pasien, p_id_dokter, p_id_jadwal, p_keluhan, 'MENUNGGU');

            SET p_id_kunjungan_baru = LAST_INSERT_ID();
            SET p_pesan = CONCAT('BERHASIL: Kunjungan terdaftar dengan nomor antrean ', v_no_antrean);
        END IF;
    END IF;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_hitung_dan_terbitkan_tagihan` (IN `p_id_kunjungan` INT)   BEGIN
    DECLARE v_biaya_konsultasi DECIMAL(12,2) DEFAULT 0.00;
    DECLARE v_biaya_tindakan DECIMAL(12,2) DEFAULT 0.00;
    DECLARE v_biaya_obat DECIMAL(12,2) DEFAULT 0.00;
    DECLARE v_total DECIMAL(12,2) DEFAULT 0.00;

    -- Ambil tarif konsultasi dokter
    SELECT d.tarif_konsultasi INTO v_biaya_konsultasi
    FROM kunjungan k
    INNER JOIN dokter d ON k.id_dokter = d.id_dokter
    WHERE k.id_kunjungan = p_id_kunjungan;

    -- Hitung total biaya tindakan medis
    SELECT COALESCE(SUM(subtotal_biaya), 0.00) INTO v_biaya_tindakan
    FROM kunjungan_tindakan
    WHERE id_kunjungan = p_id_kunjungan;

    -- Hitung total biaya obat dari resep
    SELECT COALESCE(SUM(dr.subtotal_obat), 0.00) INTO v_biaya_obat
    FROM resep r
    INNER JOIN detail_resep dr ON r.id_resep = dr.id_resep
    WHERE r.id_kunjungan = p_id_kunjungan
      AND r.status_tebus <> 'BATAL';

    SET v_total = v_biaya_konsultasi + v_biaya_tindakan + v_biaya_obat;

    -- Insert atau update tagihan
    INSERT INTO tagihan (id_kunjungan, biaya_konsultasi, biaya_tindakan, biaya_obat, total_tagihan, status_pembayaran)
    VALUES (p_id_kunjungan, v_biaya_konsultasi, v_biaya_tindakan, v_biaya_obat, v_total, 'BELUM_LUNAS')
    ON DUPLICATE KEY UPDATE
        biaya_konsultasi = v_biaya_konsultasi,
        biaya_tindakan = v_biaya_tindakan,
        biaya_obat = v_biaya_obat,
        total_tagihan = v_total;
END$$

--
-- Functions
--
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_hitung_umur_pasien` (`p_tanggal_lahir` DATE) RETURNS INT(11) DETERMINISTIC BEGIN
    IF p_tanggal_lahir IS NULL THEN
        RETURN NULL;
    END IF;
    RETURN TIMESTAMPDIFF(YEAR, p_tanggal_lahir, CURDATE());
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `audit_log`
--

CREATE TABLE `audit_log` (
  `id_log` int(11) NOT NULL,
  `nama_tabel` varchar(50) NOT NULL,
  `aksi` varchar(20) NOT NULL,
  `id_referensi` varchar(50) NOT NULL,
  `detail_perubahan` text NOT NULL,
  `waktu_kejadian` timestamp NOT NULL DEFAULT current_timestamp(),
  `user_db` varchar(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `audit_log`
--

INSERT INTO `audit_log` (`id_log`, `nama_tabel`, `aksi`, `id_referensi`, `detail_perubahan`, `waktu_kejadian`, `user_db`) VALUES
(1, 'tagihan', 'UPDATE', '15', 'Status: BELUM_LUNAS -> LUNAS | Total: 730000.00 -> 730000.00', '2026-12-25 08:28:35', 'root@localhost');

-- --------------------------------------------------------

--
-- Table structure for table `detail_resep`
--

CREATE TABLE `detail_resep` (
  `id_resep` int(11) NOT NULL,
  `id_obat` int(11) NOT NULL,
  `jumlah` int(11) NOT NULL,
  `dosis` varchar(50) NOT NULL,
  `aturan_pakai` varchar(100) NOT NULL,
  `subtotal_obat` decimal(12,2) NOT NULL DEFAULT 0.00
) ;

--
-- Dumping data for table `detail_resep`
--

INSERT INTO `detail_resep` (`id_resep`, `id_obat`, `jumlah`, `dosis`, `aturan_pakai`, `subtotal_obat`) VALUES
(1, 1, 2, '500mg', '3x1 sesudah makan', 10000.00),
(1, 14, 1, '500mg', '1x1 pagi hari', 7500.00),
(2, 5, 2, '20mg', '2x1 sebelum makan', 36000.00),
(3, 3, 2, '5mg', '1x1 pagi hari', 30000.00),
(4, 8, 1, '500mg', '3x1 bila nyeri', 9000.00),
(5, 4, 3, '500mg', '2x1 sesudah makan', 30000.00),
(6, 12, 2, '400mcg', '1x1 sehari', 22000.00),
(7, 7, 1, '2mg/5ml', '3x1 sendok takar', 22000.00),
(8, 3, 2, '5mg', '1x1 pagi hari', 30000.00),
(8, 13, 1, '2.5mg', '1x1 pagi hari', 25000.00),
(9, 10, 1, '1 tetes', '3x1 mata kanan-kiri', 38000.00),
(10, 6, 1, '10mg', '1x1 malam hari', 8000.00),
(10, 11, 1, '2.5%', '2x1 oles tipis', 16000.00),
(11, 9, 2, '10mg', '1x1 malam hari', 28000.00),
(12, 15, 1, '100mg/5ml', '3x1 sendok takar', 20000.00),
(13, 8, 1, '500mg', '2x1 bila ngilu', 9000.00),
(14, 12, 2, '400mcg', '1x1 sehari', 22000.00),
(14, 14, 1, '500mg', '1x1 sehari', 7500.00),
(15, 3, 1, '5mg', '1x1 pagi hari', 15000.00),
(15, 13, 2, '2.5mg', '1x1 pagi hari', 50000.00);

--
-- Triggers `detail_resep`
--
DELIMITER $$
CREATE TRIGGER `trg_detail_resep_kurangi_stok` BEFORE INSERT ON `detail_resep` FOR EACH ROW BEGIN
    DECLARE v_stok_sekarang INT;
    DECLARE v_harga DECIMAL(12,2);

    SELECT stok, harga_satuan INTO v_stok_sekarang, v_harga
    FROM obat
    WHERE id_obat = NEW.id_obat
    FOR UPDATE;

    IF v_stok_sekarang < NEW.jumlah THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Stok obat tidak mencukupi untuk resep ini.';
    END IF;

    -- Hitung subtotal otomatis jika belum diisi atau 0
    IF NEW.subtotal_obat = 0 THEN
        SET NEW.subtotal_obat = NEW.jumlah * v_harga;
    END IF;

    -- Kurangi stok obat
    UPDATE obat
    SET stok = stok - NEW.jumlah
    WHERE id_obat = NEW.id_obat;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `dokter`
--

CREATE TABLE `dokter` (
  `id_dokter` int(11) NOT NULL,
  `nip` varchar(20) NOT NULL,
  `nama_dokter` varchar(100) NOT NULL,
  `spesialisasi` varchar(80) NOT NULL,
  `no_str` varchar(30) NOT NULL,
  `tarif_konsultasi` decimal(12,2) NOT NULL DEFAULT 100000.00,
  `id_poliklinik` int(11) NOT NULL,
  `id_dokter_supervisor` int(11) DEFAULT NULL
) ;

--
-- Dumping data for table `dokter`
--

INSERT INTO `dokter` (`id_dokter`, `nip`, `nama_dokter`, `spesialisasi`, `no_str`, `tarif_konsultasi`, `id_poliklinik`, `id_dokter_supervisor`) VALUES
(1, '1978010101', 'dr. Hendra Wijaya, Sp.PD', 'Penyakit Dalam', 'STR-3301001', 175000.00, 4, NULL),
(2, '1980021502', 'dr. Siti Rahmawati', 'Dokter Umum', 'STR-3301002', 75000.00, 1, NULL),
(3, '1982052003', 'dr. Budi Santoso, Sp.A', 'Kesehatan Anak', 'STR-3301003', 160000.00, 2, NULL),
(4, '1983091004', 'drg. Maya Lestari', 'Kedokteran Gigi', 'STR-3301004', 120000.00, 3, NULL),
(5, '1979120505', 'dr. Agus Pratama, Sp.JP', 'Jantung & Pembuluh Darah', 'STR-3301005', 225000.00, 5, NULL),
(6, '1985031806', 'dr. Rina Kusuma, Sp.M', 'Ilmu Kesehatan Mata', 'STR-3301006', 165000.00, 6, NULL),
(7, '1986072207', 'dr. Dewi Anggraini, Sp.KK', 'Kulit & Kelamin', 'STR-3301007', 160000.00, 7, NULL),
(8, '1984111408', 'dr. Bambang Suryo, Sp.OG', 'Obstetri & Ginekologi', 'STR-3301008', 190000.00, 8, NULL),
(9, '1990012509', 'dr. Andi Nugroho', 'Dokter Umum', 'STR-3301009', 75000.00, 1, 2),
(10, '1991041210', 'dr. Putri Permata', 'Dokter Umum', 'STR-3301010', 75000.00, 1, 2),
(11, '1988063011', 'dr. Fajar Ramadhan, Sp.PD', 'Penyakit Dalam', 'STR-3301011', 170000.00, 4, 1),
(12, '1989081912', 'dr. Ratna Sari, Sp.A', 'Kesehatan Anak', 'STR-3301012', 155000.00, 2, 3),
(13, '1992020813', 'drg. Kevin Hartono', 'Kedokteran Gigi', 'STR-3301013', 115000.00, 3, 4),
(14, '1987101514', 'dr. Yoga Prasetyo, Sp.JP', 'Jantung & Pembuluh Darah', 'STR-3301014', 215000.00, 5, 5),
(15, '1990122815', 'dr. Larasati Putri, Sp.OG', 'Obstetri & Ginekologi', 'STR-3301015', 185000.00, 8, 8);

-- --------------------------------------------------------

--
-- Table structure for table `jadwal_praktik`
--

CREATE TABLE `jadwal_praktik` (
  `id_jadwal` int(11) NOT NULL,
  `id_dokter` int(11) NOT NULL,
  `hari` enum('SENIN','SELASA','RABU','KAMIS','JUMAT','SABTU') NOT NULL,
  `jam_mulai` time NOT NULL,
  `jam_selesai` time NOT NULL,
  `status_aktif` tinyint(1) NOT NULL DEFAULT 1
) ;

--
-- Dumping data for table `jadwal_praktik`
--

INSERT INTO `jadwal_praktik` (`id_jadwal`, `id_dokter`, `hari`, `jam_mulai`, `jam_selesai`, `status_aktif`) VALUES
(1, 1, 'SENIN', '08:00:00', '12:00:00', 1),
(2, 2, 'SENIN', '08:00:00', '14:00:00', 1),
(3, 3, 'SELASA', '09:00:00', '13:00:00', 1),
(4, 4, 'SELASA', '10:00:00', '15:00:00', 1),
(5, 5, 'RABU', '08:00:00', '12:00:00', 1),
(6, 6, 'RABU', '13:00:00', '17:00:00', 1),
(7, 7, 'KAMIS', '09:00:00', '13:00:00', 1),
(8, 8, 'KAMIS', '14:00:00', '18:00:00', 1),
(9, 9, 'JUMAT', '08:00:00', '12:00:00', 1),
(10, 10, 'SABTU', '08:00:00', '12:00:00', 1),
(11, 11, 'RABU', '08:00:00', '12:00:00', 1),
(12, 12, 'KAMIS', '08:00:00', '12:00:00', 1),
(13, 13, 'JUMAT', '13:00:00', '17:00:00', 1),
(14, 14, 'SABTU', '09:00:00', '12:00:00', 1),
(15, 15, 'SENIN', '13:00:00', '17:00:00', 1);

-- --------------------------------------------------------

--
-- Table structure for table `kartu_asuransi`
--

CREATE TABLE `kartu_asuransi` (
  `id_kartu` int(11) NOT NULL,
  `id_pasien` int(11) NOT NULL,
  `nama_provider` varchar(80) NOT NULL,
  `no_polis` varchar(40) NOT NULL,
  `kelas_layanan` enum('KELAS_1','KELAS_2','KELAS_3','VIP') NOT NULL DEFAULT 'KELAS_2',
  `tanggal_berlaku` date NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `kartu_asuransi`
--

INSERT INTO `kartu_asuransi` (`id_kartu`, `id_pasien`, `nama_provider`, `no_polis`, `kelas_layanan`, `tanggal_berlaku`) VALUES
(1, 1, 'BPJS Kesehatan', '0001234560001', 'KELAS_1', '2028-12-31'),
(2, 2, 'BPJS Kesehatan', '0001234560002', 'KELAS_2', '2028-12-31'),
(3, 3, 'Prudential', 'PRU-88001122', 'VIP', '2027-06-30'),
(4, 4, 'BPJS Kesehatan', '0001234560004', 'KELAS_3', '2028-12-31'),
(5, 5, 'BPJS Kesehatan', '0001234560005', 'KELAS_2', '2028-12-31'),
(6, 6, 'Allianz', 'ALZ-55002211', 'KELAS_1', '2027-10-15'),
(7, 7, 'BPJS Kesehatan', '0001234560007', 'KELAS_1', '2028-12-31'),
(8, 8, 'BPJS Kesehatan', '0001234560008', 'KELAS_2', '2028-12-31'),
(9, 9, 'AXA Mandiri', 'AXA-99110022', 'VIP', '2027-08-20'),
(10, 10, 'BPJS Kesehatan', '0001234560010', 'KELAS_3', '2028-12-31'),
(11, 11, 'BPJS Kesehatan', '0001234560011', 'KELAS_1', '2028-12-31'),
(12, 12, 'Prudential', 'PRU-88001199', 'KELAS_1', '2027-09-01'),
(13, 13, 'BPJS Kesehatan', '0001234560013', 'KELAS_2', '2028-12-31'),
(14, 14, 'BPJS Kesehatan', '0001234560014', 'KELAS_1', '2028-12-31'),
(15, 15, 'BPJS Kesehatan', '0001234560015', 'KELAS_3', '2028-12-31');

-- --------------------------------------------------------

--
-- Table structure for table `kontak_darurat`
--

CREATE TABLE `kontak_darurat` (
  `id_pasien` int(11) NOT NULL,
  `urutan_kontak` int(11) NOT NULL,
  `nama_kontak` varchar(100) NOT NULL,
  `hubungan` varchar(40) NOT NULL,
  `no_telepon` varchar(20) NOT NULL
) ;

--
-- Dumping data for table `kontak_darurat`
--

INSERT INTO `kontak_darurat` (`id_pasien`, `urutan_kontak`, `nama_kontak`, `hubungan`, `no_telepon`) VALUES
(1, 1, 'Dewi Fauzi', 'Istri', '081311110001'),
(2, 1, 'Hasanudin', 'Ayah', '081311110002'),
(3, 1, 'Ratna Prasetyo', 'Istri', '081311110003'),
(4, 1, 'Siti Aminah', 'Ibu', '081311110004'),
(5, 1, 'Yuni Riyadi', 'Istri', '081311110005'),
(6, 1, 'Andi Saputra', 'Suami', '081311110006'),
(7, 1, 'Budi Akbar', 'Ayah', '081311110007'),
(8, 1, 'Teguh Wahyono', 'Anak', '081311110008'),
(9, 1, 'Rina Setiawan', 'Istri', '081311110009'),
(10, 1, 'Sumarno', 'Ayah', '081311110010'),
(11, 1, 'Endang Susanto', 'Istri', '081311110011'),
(12, 1, 'Firdaus', 'Ayah', '081311110012'),
(13, 1, 'Mega Anggara', 'Istri', '081311110013'),
(14, 1, 'Wahyu Handayani', 'Kakak', '081311110014'),
(15, 1, 'Kurniawan', 'Anak', '081311110015'),
(15, 2, 'Siti Aminah', 'Anak', '081311110016');

-- --------------------------------------------------------

--
-- Table structure for table `kunjungan`
--

CREATE TABLE `kunjungan` (
  `id_kunjungan` int(11) NOT NULL,
  `no_antrean` varchar(15) NOT NULL,
  `id_pasien` int(11) NOT NULL,
  `id_dokter` int(11) NOT NULL,
  `id_jadwal` int(11) NOT NULL,
  `tanggal_kunjungan` datetime NOT NULL DEFAULT current_timestamp(),
  `keluhan_utama` text NOT NULL,
  `diagnosis_utama` varchar(200) DEFAULT NULL,
  `status_kunjungan` enum('MENUNGGU','DIPERIKSA','SELESAI','BATAL') NOT NULL DEFAULT 'MENUNGGU'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `kunjungan`
--

INSERT INTO `kunjungan` (`id_kunjungan`, `no_antrean`, `id_pasien`, `id_dokter`, `id_jadwal`, `tanggal_kunjungan`, `keluhan_utama`, `diagnosis_utama`, `status_kunjungan`) VALUES
(1, 'A-001', 1, 2, 2, '2026-12-01 08:30:00', 'Demam dan sakit kepala sejak 2 hari', 'ISPA Ringan', 'SELESAI'),
(2, 'A-002', 2, 1, 1, '2026-12-01 09:15:00', 'Nyeri ulu hati dan mual', 'Gastritis Akut', 'SELESAI'),
(3, 'A-003', 3, 5, 5, '2026-12-02 08:45:00', 'Dada berdebar saat aktivitas berat', 'Hipertensi Grade 1', 'SELESAI'),
(4, 'A-004', 4, 4, 4, '2026-12-02 10:30:00', 'Gigi geraham kanan berlubang dan ngilu', 'Karies Dentis', 'SELESAI'),
(5, 'A-005', 5, 1, 1, '2026-12-03 09:00:00', 'Kontrol gula darah rutin dan sering haus', 'Diabetes Mellitus Tipe 2', 'SELESAI'),
(6, 'A-006', 6, 8, 8, '2026-12-03 14:20:00', 'Kontrol kehamilan trimester 2', 'Kehamilan Normal 20 Minggu', 'SELESAI'),
(7, 'A-007', 7, 3, 3, '2026-12-04 09:30:00', 'Batuk berdahak dan sesak napas', 'Bronkitis Akut Anak', 'SELESAI'),
(8, 'A-008', 8, 5, 5, '2026-12-05 08:20:00', 'Tekanan darah tinggi dan pusing', 'Hipertensi Esensial', 'SELESAI'),
(9, 'A-009', 9, 6, 6, '2026-12-05 13:45:00', 'Mata merah dan terasa perih', 'Konjungtivitis Bakterial', 'SELESAI'),
(10, 'A-010', 10, 7, 7, '2026-12-06 09:50:00', 'Ruam gatal kemerahan di lengan', 'Dermatitis Kontak Alergi', 'SELESAI'),
(11, 'A-011', 11, 11, 11, '2026-12-07 08:40:00', 'Kolesterol tinggi dan tengkuk pegal', 'Dislipidemia', 'SELESAI'),
(12, 'A-012', 12, 12, 12, '2026-12-08 09:10:00', 'Demam tinggi sejak semalam', 'Febris Viral', 'SELESAI'),
(13, 'A-013', 13, 13, 13, '2026-12-09 13:30:00', 'Karang gigi menumpuk', 'Kalkulus Supragingiva', 'SELESAI'),
(14, 'A-014', 14, 15, 15, '2026-12-10 14:00:00', 'Kontrol kehamilan rutin', 'Kehamilan Normal 14 Minggu', 'SELESAI'),
(15, 'A-015', 15, 14, 14, '2026-12-11 09:30:00', 'Sesak ringan dan nyeri dada', 'Angina Pektoris Stabil', 'SELESAI'),
(16, 'A-016', 1, 9, 9, '2026-12-15 08:30:00', 'Luka lecet akibat terjatuh', 'Vulnus Excoriatum', 'SELESAI'),
(17, 'A-017', 5, 1, 1, '2026-12-18 09:15:00', 'Kontrol ulang gula darah', 'Diabetes Mellitus Terkontrol', 'DIPERIKSA'),
(18, 'A-018', 2, 10, 10, '2026-12-20 08:50:00', 'Batuk pilek ringan', NULL, 'MENUNGGU'),
(19, 'A-001', 3, 2, 2, '2026-12-25 15:28:15', 'Kontrol demam ringan', NULL, 'MENUNGGU'),
(20, 'A-002', 3, 2, 2, '2026-12-25 15:28:16', 'Kontrol demam ringan', NULL, 'MENUNGGU');

-- --------------------------------------------------------

--
-- Table structure for table `kunjungan_tindakan`
--

CREATE TABLE `kunjungan_tindakan` (
  `id_kunjungan` int(11) NOT NULL,
  `id_tindakan` int(11) NOT NULL,
  `jumlah` int(11) NOT NULL DEFAULT 1,
  `catatan` varchar(200) DEFAULT NULL,
  `subtotal_biaya` decimal(12,2) NOT NULL
) ;

--
-- Dumping data for table `kunjungan_tindakan`
--

INSERT INTO `kunjungan_tindakan` (`id_kunjungan`, `id_tindakan`, `jumlah`, `catatan`, `subtotal_biaya`) VALUES
(1, 1, 1, 'Tensi normal 110/70', 25000.00),
(2, 1, 1, 'Tensi 120/80', 25000.00),
(3, 4, 1, 'EKG sinus rhythm', 150000.00),
(4, 6, 1, 'Tambal gigi 46', 300000.00),
(5, 2, 1, 'GDS 215 mg/dL', 45000.00),
(6, 9, 1, 'Janin sehat', 200000.00),
(7, 7, 1, 'Nebulizer 15 menit', 85000.00),
(8, 4, 1, 'EKG kontrol hipertensi', 150000.00),
(9, 10, 1, 'Visus 6/6', 60000.00),
(10, 1, 1, 'Pemeriksaan umum', 25000.00),
(11, 1, 1, 'Tensi 130/85', 25000.00),
(11, 3, 1, 'Kolesterol total 245 mg/dL', 65000.00),
(12, 11, 1, 'Cek darah lengkap', 120000.00),
(13, 5, 1, 'Scaling rahang atas & bawah', 250000.00),
(14, 9, 1, 'USG kontrol', 200000.00),
(15, 14, 1, 'Ekokardiografi', 450000.00),
(16, 8, 1, 'Pembersihan luka & perban', 75000.00),
(17, 1, 1, 'Cek tensi ulang 120/80', 25000.00),
(17, 2, 1, 'GDS 140 mg/dL', 45000.00);

-- --------------------------------------------------------

--
-- Table structure for table `obat`
--

CREATE TABLE `obat` (
  `id_obat` int(11) NOT NULL,
  `kode_obat` varchar(15) NOT NULL,
  `nama_obat` varchar(120) NOT NULL,
  `bentuk_sediaan` varchar(40) NOT NULL,
  `satuan` varchar(30) NOT NULL,
  `stok` int(11) NOT NULL DEFAULT 0,
  `harga_satuan` decimal(12,2) NOT NULL,
  `tanggal_kadaluarsa` date NOT NULL
) ;

--
-- Dumping data for table `obat`
--

INSERT INTO `obat` (`id_obat`, `kode_obat`, `nama_obat`, `bentuk_sediaan`, `satuan`, `stok`, `harga_satuan`, `tanggal_kadaluarsa`) VALUES
(1, 'OBT-001', 'Paracetamol 500mg', 'Tablet', 'Strip', 250, 5000.00, '2028-05-01'),
(2, 'OBT-002', 'Amoxicillin 500mg', 'Kapsul', 'Strip', 180, 12000.00, '2027-11-15'),
(3, 'OBT-003', 'Amlodipine 5mg', 'Tablet', 'Strip', 140, 15000.00, '2028-02-20'),
(4, 'OBT-004', 'Metformin 500mg', 'Tablet', 'Strip', 160, 10000.00, '2028-04-10'),
(5, 'OBT-005', 'Omeprazole 20mg', 'Kapsul', 'Strip', 120, 18000.00, '2027-12-30'),
(6, 'OBT-006', 'Cetirizine 10mg', 'Tablet', 'Strip', 200, 8000.00, '2028-06-01'),
(7, 'OBT-007', 'Salbutamol Sirup 100ml', 'Sirup', 'Botol', 65, 22000.00, '2027-09-18'),
(8, 'OBT-008', 'Asam Mefenamat 500mg', 'Tablet', 'Strip', 190, 9000.00, '2028-01-25'),
(9, 'OBT-009', 'Simvastatin 10mg', 'Tablet', 'Strip', 130, 14000.00, '2028-03-14'),
(10, 'OBT-010', 'Cendo Xitrol Tetes Mata', 'Tetes', 'Botol', 45, 38000.00, '2027-08-12'),
(11, 'OBT-011', 'Hydrocortisone Cream 2.5%', 'Salep', 'Tube', 80, 16000.00, '2027-10-05'),
(12, 'OBT-012', 'Asam Folat 400mcg', 'Tablet', 'Strip', 150, 11000.00, '2028-07-19'),
(13, 'OBT-013', 'Bisoprolol 2.5mg', 'Tablet', 'Strip', 90, 25000.00, '2028-01-10'),
(14, 'OBT-014', 'Vitamin C 500mg', 'Tablet', 'Strip', 300, 7500.00, '2028-09-30'),
(15, 'OBT-015', 'Ibuprofen Sirup Anak', 'Sirup', 'Botol', 75, 20000.00, '2027-11-22');

-- --------------------------------------------------------

--
-- Table structure for table `pasien`
--

CREATE TABLE `pasien` (
  `id_pasien` int(11) NOT NULL,
  `no_rm` varchar(15) NOT NULL,
  `nik` char(16) NOT NULL,
  `nama_lengkap` varchar(100) NOT NULL,
  `tanggal_lahir` date NOT NULL,
  `jenis_kelamin` enum('L','P') NOT NULL,
  `golongan_darah` enum('A','B','AB','O','TIDAK_TAHU') NOT NULL DEFAULT 'TIDAK_TAHU',
  `alamat` text NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ;

--
-- Dumping data for table `pasien`
--

INSERT INTO `pasien` (`id_pasien`, `no_rm`, `nik`, `nama_lengkap`, `tanggal_lahir`, `jenis_kelamin`, `golongan_darah`, `alamat`, `created_at`) VALUES
(1, 'RM-2026-0001', '3315011205900001', 'Ahmad Fauzi', '1990-05-12', 'L', 'O', 'Jl. Pemuda No. 14, Purwodadi', '2026-12-25 08:26:48'),
(2, 'RM-2026-0002', '3315014508950002', 'Siti Nurhaliza', '1995-08-05', 'P', 'A', 'Jl. Diponegoro No. 27, Purwodadi', '2026-12-25 08:26:48'),
(3, 'RM-2026-0003', '3315022003850003', 'Eko Prasetyo', '1985-03-20', 'L', 'B', 'Jl. R. Suprapto No. 8, Grobogan', '2026-12-25 08:26:48'),
(4, 'RM-2026-0004', '3315035511000004', 'Nadia Kartika', '2000-11-15', 'P', 'AB', 'Jl. Ahmad Yani No. 42, Purwodadi', '2026-12-25 08:26:48'),
(5, 'RM-2026-0005', '3315041007780005', 'Slamet Riyadi', '1978-07-10', 'L', 'O', 'Desa Kuripan RT 02/03, Purwodadi', '2026-12-25 08:26:48'),
(6, 'RM-2026-0006', '3315056209920006', 'Wulan Dari', '1992-09-22', 'P', 'A', 'Jl. Gajah Mada No. 19, Gubug', '2026-12-25 08:26:48'),
(7, 'RM-2026-0007', '3315061804180007', 'Rafi Akbar', '2018-04-18', 'L', 'B', 'Jl. Untung Suropati No. 5, Purwodadi', '2026-12-25 08:26:48'),
(8, 'RM-2026-0008', '3315075001650008', 'Sri Wahyuni', '1965-01-10', 'P', 'O', 'Jl. Kartini No. 33, Wirosari', '2026-12-25 08:26:48'),
(9, 'RM-2026-0009', '3315082512880009', 'Bagus Setiawan', '1988-12-25', 'L', 'A', 'Jl. S. Parman No. 11, Purwodadi', '2026-12-25 08:26:48'),
(10, 'RM-2026-0010', '3315094806970010', 'Intan Permatasari', '1997-06-08', 'P', 'TIDAK_TAHU', 'Desa Getasrejo RT 01/02, Grobogan', '2026-12-25 08:26:48'),
(11, 'RM-2026-0011', '3315101402720011', 'Heri Susanto', '1972-02-14', 'L', 'AB', 'Jl. MT Haryono No. 76, Purwodadi', '2026-12-25 08:26:48'),
(12, 'RM-2026-0012', '3315116903150012', 'Aisyah Azzahra', '2015-03-29', 'P', 'O', 'Jl. Bhayangkara No. 21, Purwodadi', '2026-12-25 08:26:48'),
(13, 'RM-2026-0013', '3315120310810013', 'Dimas Anggara', '1981-10-03', 'L', 'B', 'Jl. Hayam Wuruk No. 9, Godong', '2026-12-25 08:26:48'),
(14, 'RM-2026-0014', '3315135704940014', 'Lestari Handayani', '1994-04-17', 'P', 'A', 'Jl. Pahlawan No. 60, Purwodadi', '2026-12-25 08:26:48'),
(15, 'RM-2026-0015', '3315142208600015', 'Suyatno', '1960-08-22', 'L', 'O', 'Desa Ngraji RT 04/01, Purwodadi', '2026-12-25 08:26:48');

-- --------------------------------------------------------

--
-- Table structure for table `pasien_telepon`
--

CREATE TABLE `pasien_telepon` (
  `id_pasien` int(11) NOT NULL,
  `no_telepon` varchar(20) NOT NULL,
  `jenis_telepon` enum('PRIBADI','KANTOR','WHATSAPP') NOT NULL DEFAULT 'PRIBADI'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `pasien_telepon`
--

INSERT INTO `pasien_telepon` (`id_pasien`, `no_telepon`, `jenis_telepon`) VALUES
(1, '081234567801', 'WHATSAPP'),
(1, '085678901201', 'KANTOR'),
(2, '081234567802', 'WHATSAPP'),
(3, '081234567803', 'PRIBADI'),
(4, '081234567804', 'WHATSAPP'),
(5, '0292421105', 'KANTOR'),
(5, '081234567805', 'PRIBADI'),
(6, '081234567806', 'WHATSAPP'),
(7, '081234567807', 'PRIBADI'),
(8, '081234567808', 'PRIBADI'),
(9, '081234567809', 'WHATSAPP'),
(10, '081234567810', 'WHATSAPP'),
(11, '081234567811', 'PRIBADI'),
(11, '081900001111', 'WHATSAPP'),
(12, '081234567812', 'PRIBADI'),
(13, '081234567813', 'WHATSAPP'),
(14, '081234567814', 'WHATSAPP'),
(15, '081234567815', 'PRIBADI');

-- --------------------------------------------------------

--
-- Table structure for table `poliklinik`
--

CREATE TABLE `poliklinik` (
  `id_poliklinik` int(11) NOT NULL,
  `kode_poli` varchar(10) NOT NULL,
  `nama_poli` varchar(100) NOT NULL,
  `lokasi_lantai` int(11) NOT NULL,
  `kuota_harian` int(11) NOT NULL DEFAULT 30
) ;

--
-- Dumping data for table `poliklinik`
--

INSERT INTO `poliklinik` (`id_poliklinik`, `kode_poli`, `nama_poli`, `lokasi_lantai`, `kuota_harian`) VALUES
(1, 'POL-UMM', 'Poliklinik Umum', 1, 50),
(2, 'POL-ANK', 'Poliklinik Anak', 1, 35),
(3, 'POL-GIG', 'Poliklinik Gigi & Mulut', 2, 25),
(4, 'POL-PDL', 'Poliklinik Penyakit Dalam', 2, 30),
(5, 'POL-JTG', 'Poliklinik Jantung', 3, 20),
(6, 'POL-MAT', 'Poliklinik Mata', 3, 25),
(7, 'POL-KLT', 'Poliklinik Kulit & Kelamin', 2, 25),
(8, 'POL-OBG', 'Poliklinik Kebidanan & Kandungan', 3, 30);

-- --------------------------------------------------------

--
-- Table structure for table `resep`
--

CREATE TABLE `resep` (
  `id_resep` int(11) NOT NULL,
  `id_kunjungan` int(11) NOT NULL,
  `tanggal_resep` datetime NOT NULL DEFAULT current_timestamp(),
  `status_tebus` enum('BELUM_DITEBUS','SUDAH_DITEBUS','BATAL') NOT NULL DEFAULT 'BELUM_DITEBUS',
  `catatan_apoteker` varchar(200) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `resep`
--

INSERT INTO `resep` (`id_resep`, `id_kunjungan`, `tanggal_resep`, `status_tebus`, `catatan_apoteker`) VALUES
(1, 1, '2026-12-01 09:00:00', 'SUDAH_DITEBUS', 'Diserahkan lengkap'),
(2, 2, '2026-12-01 09:45:00', 'SUDAH_DITEBUS', 'Minum sebelum makan'),
(3, 3, '2026-12-02 09:20:00', 'SUDAH_DITEBUS', 'Kontrol 2 minggu lagi'),
(4, 4, '2026-12-02 11:15:00', 'SUDAH_DITEBUS', 'Bila nyeri saja'),
(5, 5, '2026-12-03 09:30:00', 'SUDAH_DITEBUS', 'Minum rutin sesudah makan'),
(6, 6, '2026-12-03 14:55:00', 'SUDAH_DITEBUS', 'Suplemen kehamilan'),
(7, 7, '2026-12-04 10:15:00', 'SUDAH_DITEBUS', 'Kocok dahulu'),
(8, 8, '2026-12-05 08:55:00', 'SUDAH_DITEBUS', 'Monitor tensi harian'),
(9, 9, '2026-12-05 14:15:00', 'SUDAH_DITEBUS', 'Teteskan 3x sehari'),
(10, 10, '2026-12-06 10:20:00', 'SUDAH_DITEBUS', 'Oles tipis pada ruam'),
(11, 11, '2026-12-07 09:15:00', 'SUDAH_DITEBUS', 'Minum malam hari'),
(12, 12, '2026-12-08 09:45:00', 'SUDAH_DITEBUS', 'Bila demam >37.5C'),
(13, 13, '2026-12-09 14:10:00', 'SUDAH_DITEBUS', 'Kumuran antiseptik'),
(14, 14, '2026-12-10 14:35:00', 'SUDAH_DITEBUS', 'Vitamin rutin'),
(15, 15, '2026-12-11 10:15:00', 'SUDAH_DITEBUS', 'Sudah ditebus dan diserahkan kepada pasien');

-- --------------------------------------------------------

--
-- Table structure for table `tagihan`
--

CREATE TABLE `tagihan` (
  `id_tagihan` int(11) NOT NULL,
  `id_kunjungan` int(11) NOT NULL,
  `tanggal_tagihan` datetime NOT NULL DEFAULT current_timestamp(),
  `biaya_konsultasi` decimal(12,2) NOT NULL DEFAULT 0.00,
  `biaya_tindakan` decimal(12,2) NOT NULL DEFAULT 0.00,
  `biaya_obat` decimal(12,2) NOT NULL DEFAULT 0.00,
  `total_tagihan` decimal(12,2) NOT NULL DEFAULT 0.00,
  `metode_pembayaran` enum('TUNAI','DEBIT','QRIS','ASURANSI') DEFAULT NULL,
  `status_pembayaran` enum('BELUM_LUNAS','LUNAS','BATAL') NOT NULL DEFAULT 'BELUM_LUNAS'
) ;

--
-- Dumping data for table `tagihan`
--

INSERT INTO `tagihan` (`id_tagihan`, `id_kunjungan`, `tanggal_tagihan`, `biaya_konsultasi`, `biaya_tindakan`, `biaya_obat`, `total_tagihan`, `metode_pembayaran`, `status_pembayaran`) VALUES
(1, 1, '2026-12-01 09:10:00', 75000.00, 25000.00, 17500.00, 117500.00, 'ASURANSI', 'LUNAS'),
(2, 2, '2026-12-01 09:55:00', 175000.00, 25000.00, 36000.00, 236000.00, 'ASURANSI', 'LUNAS'),
(3, 3, '2026-12-02 09:30:00', 225000.00, 150000.00, 30000.00, 405000.00, 'DEBIT', 'LUNAS'),
(4, 4, '2026-12-02 11:25:00', 120000.00, 300000.00, 9000.00, 429000.00, 'QRIS', 'LUNAS'),
(5, 5, '2026-12-03 09:40:00', 175000.00, 45000.00, 30000.00, 250000.00, 'ASURANSI', 'LUNAS'),
(6, 6, '2026-12-03 15:05:00', 190000.00, 200000.00, 22000.00, 412000.00, 'TUNAI', 'LUNAS'),
(7, 7, '2026-12-04 10:25:00', 160000.00, 85000.00, 22000.00, 267000.00, 'ASURANSI', 'LUNAS'),
(8, 8, '2026-12-05 09:05:00', 225000.00, 150000.00, 55000.00, 430000.00, 'ASURANSI', 'LUNAS'),
(9, 9, '2026-12-05 14:25:00', 165000.00, 60000.00, 38000.00, 263000.00, 'QRIS', 'LUNAS'),
(10, 10, '2026-12-06 10:30:00', 160000.00, 25000.00, 24000.00, 209000.00, 'TUNAI', 'LUNAS'),
(11, 11, '2026-12-07 09:25:00', 170000.00, 90000.00, 28000.00, 288000.00, 'DEBIT', 'LUNAS'),
(12, 12, '2026-12-08 09:55:00', 155000.00, 120000.00, 20000.00, 295000.00, 'ASURANSI', 'LUNAS'),
(13, 13, '2026-12-09 14:20:00', 115000.00, 250000.00, 9000.00, 374000.00, 'QRIS', 'LUNAS'),
(14, 14, '2026-12-10 14:45:00', 185000.00, 200000.00, 29500.00, 414500.00, 'TUNAI', 'LUNAS'),
(15, 15, '2026-12-25 15:28:35', 215000.00, 450000.00, 65000.00, 730000.00, 'QRIS', 'LUNAS'),
(16, 16, '2026-12-15 09:10:00', 75000.00, 75000.00, 0.00, 150000.00, 'TUNAI', 'LUNAS'),
(17, 17, '2026-12-25 15:28:15', 175000.00, 45000.00, 0.00, 220000.00, NULL, 'BELUM_LUNAS');

--
-- Triggers `tagihan`
--
DELIMITER $$
CREATE TRIGGER `trg_audit_tagihan_update` AFTER UPDATE ON `tagihan` FOR EACH ROW BEGIN
    IF OLD.status_pembayaran <> NEW.status_pembayaran OR OLD.total_tagihan <> NEW.total_tagihan THEN
        INSERT INTO audit_log (nama_tabel, aksi, id_referensi, detail_perubahan, user_db)
        VALUES (
            'tagihan',
            'UPDATE',
            CAST(NEW.id_tagihan AS CHAR),
            CONCAT(
                'Status: ', OLD.status_pembayaran, ' -> ', NEW.status_pembayaran,
                ' | Total: ', OLD.total_tagihan, ' -> ', NEW.total_tagihan
            ),
            CURRENT_USER()
        );
    END IF;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `tindakan_medis`
--

CREATE TABLE `tindakan_medis` (
  `id_tindakan` int(11) NOT NULL,
  `kode_tindakan` varchar(15) NOT NULL,
  `nama_tindakan` varchar(120) NOT NULL,
  `kategori` varchar(50) NOT NULL,
  `tarif` decimal(12,2) NOT NULL
) ;

--
-- Dumping data for table `tindakan_medis`
--

INSERT INTO `tindakan_medis` (`id_tindakan`, `kode_tindakan`, `nama_tindakan`, `kategori`, `tarif`) VALUES
(1, 'TND-001', 'Pemeriksaan Tekanan Darah & Vital', 'Umum', 25000.00),
(2, 'TND-002', 'Cek Gula Darah Sewaktu', 'Laboratorium', 45000.00),
(3, 'TND-003', 'Cek Kolesterol Total', 'Laboratorium', 65000.00),
(4, 'TND-004', 'Elektrokardiografi (EKG)', 'Jantung', 150000.00),
(5, 'TND-005', 'Scaling Gigi Lengkap', 'Gigi', 250000.00),
(6, 'TND-006', 'Tambal Gigi Komposit', 'Gigi', 300000.00),
(7, 'TND-007', 'Nebulizer / Terapi Uap', 'Anak & Umum', 85000.00),
(8, 'TND-008', 'Perawatan Luka Ringan', 'Bedah Minor', 75000.00),
(9, 'TND-009', 'USG Kandungan 2D', 'Obgyn', 200000.00),
(10, 'TND-010', 'Pemeriksaan Tajam Penglihatan', 'Mata', 60000.00),
(11, 'TND-011', 'Cek Darah Lengkap', 'Laboratorium', 120000.00),
(12, 'TND-012', 'Injeksi Vitamin / Obat', 'Umum', 50000.00),
(13, 'TND-013', 'Krioterapi Kulit Ringan', 'Kulit', 220000.00),
(14, 'TND-014', 'Ekokardiografi', 'Jantung', 450000.00),
(15, 'TND-015', 'Imunisasi Dasar Anak', 'Anak', 130000.00);

-- --------------------------------------------------------

--
-- Stand-in structure for view `v_laporan_pendapatan_poli`
-- (See below for the actual view)
--
CREATE TABLE `v_laporan_pendapatan_poli` (
`kode_poli` varchar(10)
,`nama_poli` varchar(100)
,`total_kunjungan` bigint(21)
,`transaksi_lunas` decimal(22,0)
,`pendapatan_konsultasi` decimal(34,2)
,`pendapatan_tindakan` decimal(34,2)
,`pendapatan_obat` decimal(34,2)
,`total_pendapatan_lunas` decimal(34,2)
);

-- --------------------------------------------------------

--
-- Stand-in structure for view `v_ringkasan_kunjungan_pasien`
-- (See below for the actual view)
--
CREATE TABLE `v_ringkasan_kunjungan_pasien` (
`id_kunjungan` int(11)
,`no_antrean` varchar(15)
,`tanggal_kunjungan` datetime
,`no_rm` varchar(15)
,`nama_pasien` varchar(100)
,`umur_tahun` bigint(21)
,`nama_dokter` varchar(100)
,`nama_poli` varchar(100)
,`keluhan_utama` text
,`diagnosis_utama` varchar(200)
,`status_kunjungan` enum('MENUNGGU','DIPERIKSA','SELESAI','BATAL')
,`total_tagihan` decimal(12,2)
,`status_pembayaran` varchar(13)
);

-- --------------------------------------------------------

--
-- Stand-in structure for view `v_stok_obat_kritis`
-- (See below for the actual view)
--
CREATE TABLE `v_stok_obat_kritis` (
`id_obat` int(11)
,`kode_obat` varchar(15)
,`nama_obat` varchar(120)
,`bentuk_sediaan` varchar(40)
,`satuan` varchar(30)
,`stok` int(11)
,`harga_satuan` decimal(12,2)
,`tanggal_kadaluarsa` date
,`sisa_hari_kadaluarsa` int(7)
,`status_stok` varchar(13)
);

-- --------------------------------------------------------

--
-- Structure for view `v_laporan_pendapatan_poli`
--
DROP TABLE IF EXISTS `v_laporan_pendapatan_poli`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_laporan_pendapatan_poli`  AS SELECT `poli`.`kode_poli` AS `kode_poli`, `poli`.`nama_poli` AS `nama_poli`, count(`k`.`id_kunjungan`) AS `total_kunjungan`, sum(case when `t`.`status_pembayaran` = 'LUNAS' then 1 else 0 end) AS `transaksi_lunas`, coalesce(sum(case when `t`.`status_pembayaran` = 'LUNAS' then `t`.`biaya_konsultasi` else 0 end),0) AS `pendapatan_konsultasi`, coalesce(sum(case when `t`.`status_pembayaran` = 'LUNAS' then `t`.`biaya_tindakan` else 0 end),0) AS `pendapatan_tindakan`, coalesce(sum(case when `t`.`status_pembayaran` = 'LUNAS' then `t`.`biaya_obat` else 0 end),0) AS `pendapatan_obat`, coalesce(sum(case when `t`.`status_pembayaran` = 'LUNAS' then `t`.`total_tagihan` else 0 end),0) AS `total_pendapatan_lunas` FROM (((`poliklinik` `poli` left join `dokter` `d` on(`poli`.`id_poliklinik` = `d`.`id_poliklinik`)) left join `kunjungan` `k` on(`d`.`id_dokter` = `k`.`id_dokter`)) left join `tagihan` `t` on(`k`.`id_kunjungan` = `t`.`id_kunjungan`)) GROUP BY `poli`.`id_poliklinik`, `poli`.`kode_poli`, `poli`.`nama_poli` ;

-- --------------------------------------------------------

--
-- Structure for view `v_ringkasan_kunjungan_pasien`
--
DROP TABLE IF EXISTS `v_ringkasan_kunjungan_pasien`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_ringkasan_kunjungan_pasien`  AS SELECT `k`.`id_kunjungan` AS `id_kunjungan`, `k`.`no_antrean` AS `no_antrean`, `k`.`tanggal_kunjungan` AS `tanggal_kunjungan`, `p`.`no_rm` AS `no_rm`, `p`.`nama_lengkap` AS `nama_pasien`, timestampdiff(YEAR,`p`.`tanggal_lahir`,curdate()) AS `umur_tahun`, `d`.`nama_dokter` AS `nama_dokter`, `poli`.`nama_poli` AS `nama_poli`, `k`.`keluhan_utama` AS `keluhan_utama`, `k`.`diagnosis_utama` AS `diagnosis_utama`, `k`.`status_kunjungan` AS `status_kunjungan`, coalesce(`t`.`total_tagihan`,0) AS `total_tagihan`, coalesce(`t`.`status_pembayaran`,'BELUM_DITAGIH') AS `status_pembayaran` FROM ((((`kunjungan` `k` join `pasien` `p` on(`k`.`id_pasien` = `p`.`id_pasien`)) join `dokter` `d` on(`k`.`id_dokter` = `d`.`id_dokter`)) join `poliklinik` `poli` on(`d`.`id_poliklinik` = `poli`.`id_poliklinik`)) left join `tagihan` `t` on(`k`.`id_kunjungan` = `t`.`id_kunjungan`)) ;

-- --------------------------------------------------------

--
-- Structure for view `v_stok_obat_kritis`
--
DROP TABLE IF EXISTS `v_stok_obat_kritis`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_stok_obat_kritis`  AS SELECT `obat`.`id_obat` AS `id_obat`, `obat`.`kode_obat` AS `kode_obat`, `obat`.`nama_obat` AS `nama_obat`, `obat`.`bentuk_sediaan` AS `bentuk_sediaan`, `obat`.`satuan` AS `satuan`, `obat`.`stok` AS `stok`, `obat`.`harga_satuan` AS `harga_satuan`, `obat`.`tanggal_kadaluarsa` AS `tanggal_kadaluarsa`, to_days(`obat`.`tanggal_kadaluarsa`) - to_days(curdate()) AS `sisa_hari_kadaluarsa`, CASE WHEN `obat`.`stok` <= 50 THEN 'KRITIS' WHEN `obat`.`stok` <= 100 THEN 'PERLU_RESTOCK' ELSE 'AMAN' END AS `status_stok` FROM `obat` WHERE `obat`.`stok` <= 100 OR to_days(`obat`.`tanggal_kadaluarsa`) - to_days(curdate()) <= 365 ;

--
-- Indexes for dumped tables
--

--
-- Indexes for table `audit_log`
--
ALTER TABLE `audit_log`
  ADD PRIMARY KEY (`id_log`);

--
-- Indexes for table `detail_resep`
--
ALTER TABLE `detail_resep`
  ADD PRIMARY KEY (`id_resep`,`id_obat`),
  ADD KEY `fk_dr_obat` (`id_obat`);

--
-- Indexes for table `dokter`
--
ALTER TABLE `dokter`
  ADD PRIMARY KEY (`id_dokter`),
  ADD UNIQUE KEY `nip` (`nip`),
  ADD UNIQUE KEY `no_str` (`no_str`),
  ADD KEY `fk_dokter_poli` (`id_poliklinik`),
  ADD KEY `fk_dokter_supervisor` (`id_dokter_supervisor`);

--
-- Indexes for table `jadwal_praktik`
--
ALTER TABLE `jadwal_praktik`
  ADD PRIMARY KEY (`id_jadwal`),
  ADD KEY `fk_jadwal_dokter` (`id_dokter`);

--
-- Indexes for table `kartu_asuransi`
--
ALTER TABLE `kartu_asuransi`
  ADD PRIMARY KEY (`id_kartu`),
  ADD UNIQUE KEY `id_pasien` (`id_pasien`),
  ADD UNIQUE KEY `no_polis` (`no_polis`);

--
-- Indexes for table `kontak_darurat`
--
ALTER TABLE `kontak_darurat`
  ADD PRIMARY KEY (`id_pasien`,`urutan_kontak`);

--
-- Indexes for table `kunjungan`
--
ALTER TABLE `kunjungan`
  ADD PRIMARY KEY (`id_kunjungan`),
  ADD KEY `fk_kunjungan_pasien` (`id_pasien`),
  ADD KEY `fk_kunjungan_dokter` (`id_dokter`),
  ADD KEY `fk_kunjungan_jadwal` (`id_jadwal`),
  ADD KEY `idx_kunjungan_status_tgl` (`status_kunjungan`,`tanggal_kunjungan`);

--
-- Indexes for table `kunjungan_tindakan`
--
ALTER TABLE `kunjungan_tindakan`
  ADD PRIMARY KEY (`id_kunjungan`,`id_tindakan`),
  ADD KEY `fk_kt_tindakan` (`id_tindakan`);

--
-- Indexes for table `obat`
--
ALTER TABLE `obat`
  ADD PRIMARY KEY (`id_obat`),
  ADD UNIQUE KEY `kode_obat` (`kode_obat`);

--
-- Indexes for table `pasien`
--
ALTER TABLE `pasien`
  ADD PRIMARY KEY (`id_pasien`),
  ADD UNIQUE KEY `no_rm` (`no_rm`),
  ADD UNIQUE KEY `nik` (`nik`),
  ADD KEY `idx_pasien_nama` (`nama_lengkap`);

--
-- Indexes for table `pasien_telepon`
--
ALTER TABLE `pasien_telepon`
  ADD PRIMARY KEY (`id_pasien`,`no_telepon`);

--
-- Indexes for table `poliklinik`
--
ALTER TABLE `poliklinik`
  ADD PRIMARY KEY (`id_poliklinik`),
  ADD UNIQUE KEY `kode_poli` (`kode_poli`);

--
-- Indexes for table `resep`
--
ALTER TABLE `resep`
  ADD PRIMARY KEY (`id_resep`),
  ADD UNIQUE KEY `id_kunjungan` (`id_kunjungan`);

--
-- Indexes for table `tagihan`
--
ALTER TABLE `tagihan`
  ADD PRIMARY KEY (`id_tagihan`),
  ADD UNIQUE KEY `id_kunjungan` (`id_kunjungan`),
  ADD KEY `idx_tagihan_status_tgl` (`status_pembayaran`,`tanggal_tagihan`);

--
-- Indexes for table `tindakan_medis`
--
ALTER TABLE `tindakan_medis`
  ADD PRIMARY KEY (`id_tindakan`),
  ADD UNIQUE KEY `kode_tindakan` (`kode_tindakan`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `audit_log`
--
ALTER TABLE `audit_log`
  MODIFY `id_log` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `dokter`
--
ALTER TABLE `dokter`
  MODIFY `id_dokter` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `jadwal_praktik`
--
ALTER TABLE `jadwal_praktik`
  MODIFY `id_jadwal` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `kartu_asuransi`
--
ALTER TABLE `kartu_asuransi`
  MODIFY `id_kartu` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `kunjungan`
--
ALTER TABLE `kunjungan`
  MODIFY `id_kunjungan` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=21;

--
-- AUTO_INCREMENT for table `obat`
--
ALTER TABLE `obat`
  MODIFY `id_obat` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pasien`
--
ALTER TABLE `pasien`
  MODIFY `id_pasien` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `poliklinik`
--
ALTER TABLE `poliklinik`
  MODIFY `id_poliklinik` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `resep`
--
ALTER TABLE `resep`
  MODIFY `id_resep` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `tagihan`
--
ALTER TABLE `tagihan`
  MODIFY `id_tagihan` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `tindakan_medis`
--
ALTER TABLE `tindakan_medis`
  MODIFY `id_tindakan` int(11) NOT NULL AUTO_INCREMENT;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `detail_resep`
--
ALTER TABLE `detail_resep`
  ADD CONSTRAINT `fk_dr_obat` FOREIGN KEY (`id_obat`) REFERENCES `obat` (`id_obat`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_dr_resep` FOREIGN KEY (`id_resep`) REFERENCES `resep` (`id_resep`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Constraints for table `dokter`
--
ALTER TABLE `dokter`
  ADD CONSTRAINT `fk_dokter_poli` FOREIGN KEY (`id_poliklinik`) REFERENCES `poliklinik` (`id_poliklinik`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_dokter_supervisor` FOREIGN KEY (`id_dokter_supervisor`) REFERENCES `dokter` (`id_dokter`) ON DELETE SET NULL ON UPDATE CASCADE;

--
-- Constraints for table `jadwal_praktik`
--
ALTER TABLE `jadwal_praktik`
  ADD CONSTRAINT `fk_jadwal_dokter` FOREIGN KEY (`id_dokter`) REFERENCES `dokter` (`id_dokter`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Constraints for table `kartu_asuransi`
--
ALTER TABLE `kartu_asuransi`
  ADD CONSTRAINT `fk_asuransi_pasien` FOREIGN KEY (`id_pasien`) REFERENCES `pasien` (`id_pasien`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Constraints for table `kontak_darurat`
--
ALTER TABLE `kontak_darurat`
  ADD CONSTRAINT `fk_kontak_pasien` FOREIGN KEY (`id_pasien`) REFERENCES `pasien` (`id_pasien`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Constraints for table `kunjungan`
--
ALTER TABLE `kunjungan`
  ADD CONSTRAINT `fk_kunjungan_dokter` FOREIGN KEY (`id_dokter`) REFERENCES `dokter` (`id_dokter`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_kunjungan_jadwal` FOREIGN KEY (`id_jadwal`) REFERENCES `jadwal_praktik` (`id_jadwal`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_kunjungan_pasien` FOREIGN KEY (`id_pasien`) REFERENCES `pasien` (`id_pasien`) ON UPDATE CASCADE;

--
-- Constraints for table `kunjungan_tindakan`
--
ALTER TABLE `kunjungan_tindakan`
  ADD CONSTRAINT `fk_kt_kunjungan` FOREIGN KEY (`id_kunjungan`) REFERENCES `kunjungan` (`id_kunjungan`) ON DELETE CASCADE ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_kt_tindakan` FOREIGN KEY (`id_tindakan`) REFERENCES `tindakan_medis` (`id_tindakan`) ON UPDATE CASCADE;

--
-- Constraints for table `pasien_telepon`
--
ALTER TABLE `pasien_telepon`
  ADD CONSTRAINT `fk_telp_pasien` FOREIGN KEY (`id_pasien`) REFERENCES `pasien` (`id_pasien`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Constraints for table `resep`
--
ALTER TABLE `resep`
  ADD CONSTRAINT `fk_resep_kunjungan` FOREIGN KEY (`id_kunjungan`) REFERENCES `kunjungan` (`id_kunjungan`) ON UPDATE CASCADE;

--
-- Constraints for table `tagihan`
--
ALTER TABLE `tagihan`
  ADD CONSTRAINT `fk_tagihan_kunjungan` FOREIGN KEY (`id_kunjungan`) REFERENCES `kunjungan` (`id_kunjungan`) ON UPDATE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
