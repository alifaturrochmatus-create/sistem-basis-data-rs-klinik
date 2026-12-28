# Sistem Basis Data Rumah Sakit / Klinik Terintegrasi (Klinik Sehat Sentosa)

Proyek Ujian Akhir Semester (UAS) Mata Kuliah **Sistem Basis Data (GA07303)** — Program Studi S1 Ilmu Komputer, Fakultas Sains dan Kesehatan, Universitas An Nuur.

## Deskripsi Proyek
Repositori ini berisi rancangan konseptual, skema relasional ternormalisasi (3NF/BCNF), implementasi SQL lengkap menggunakan **MySQL / MariaDB**, komponen NoSQL menggunakan **MongoDB** untuk catatan medis semi-terstruktur, serta dokumentasi laporan dan publikasi teknis.

## Struktur Direktori
```text
sistem-rs-klinik/
├── README.md
├── docs/
│   ├── erd.dbml                      # Sumber ERD (bisa dibuka di dbdiagram.io untuk ekspor PNG/PDF)
│   ├── erd_mermaid.md                # Diagram ERD dalam format Mermaid
│   ├── laporan_proyek.md             # Laporan Proyek Lengkap (Bab 1 - Bab 8 + Lampiran)
│   └── artikel_blog_teknis.md        # Artikel Blog Teknis (800-1.200 kata) untuk Konversi UAS
├── sql/
│   ├── 01_schema.sql                 # DDL: CREATE DATABASE, TABLE, PK, FK, UNIQUE, CHECK, DEFAULT
│   ├── 02_data.sql                   # DML: Data uji fiktif (>= 15 baris per tabel utama)
│   ├── 03_queries.sql                # 12 Query Kompleks (4 Join, 4 Subquery, 4 Agregasi)
│   ├── 04_views_indexes.sql          # 3 View, 3 Indeks, dan analisis EXPLAIN sebelum/sesudah
│   ├── 05_programmability.sql        # 2 Stored Procedure, 1 Function, 2 Trigger
│   ├── 06_transactions_concurrency.sql # 2 Skenario Transaksi & 1 Simulasi Konkurensi
│   └── 07_security_backup.sql        # 3 Role/User (GRANT/REVOKE) & Prosedur Backup/Restore
└── nosql/
    └── mongodb_catatan_medis.js      # Koleksi MongoDB, 10 dokumen, CRUD, & Aggregation Pipeline
```

## Cara Menjalankan (MySQL / MariaDB)
Jalankan skrip SQL secara berurutan melalui terminal MySQL atau phpMyAdmin / DBeaver / Laragon:

```bash
mysql -u root -p < sql/01_schema.sql
mysql -u root -p rs_klinik_sentosa < sql/02_data.sql
mysql -u root -p rs_klinik_sentosa < sql/03_queries.sql
mysql -u root -p rs_klinik_sentosa < sql/04_views_indexes.sql
mysql -u root -p rs_klinik_sentosa < sql/05_programmability.sql
```

Untuk simulasi transaksi, konkurensi, dan hak akses pengguna, lihat instruksi pada `sql/06_transactions_concurrency.sql` dan `sql/07_security_backup.sql`.

## Cara Menjalankan Komponen NoSQL (MongoDB)
```bash
mongosh < nosql/mongodb_catatan_medis.js
```

## Anggota Kelompok & Pembagian Peran
| Nama Mahasiswa | NIM | Peran |
| :--- | :--- | :--- |
| *(Isi Nama Anggota 1)* | *(Isi NIM 1)* | Analis Data, Perancang ERD & Normalisasi, Dokumentasi |
| *(Isi Nama Anggota 2 - opsional)* | *(Isi NIM 2)* | Developer SQL, Penguji/QA, Implementasi NoSQL |
