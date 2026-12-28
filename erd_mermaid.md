# Diagram ERD (Mermaid) - Sistem Rumah Sakit / Klinik

```mermaid
erDiagram
    POLIKLINIK ||--o{ DOKTER : "memiliki"
    DOKTER ||--o{ DOKTER : "mensupervisi"
    DOKTER ||--o{ JADWAL_PRAKTIK : "memiliki"
    PASIEN ||--o{ PASIEN_TELEPON : "memiliki (multivalued)"
    PASIEN ||--o{ KONTAK_DARURAT : "memiliki (weak entity)"
    PASIEN ||--o| KARTU_ASURANSI : "terdaftar pada (1:1)"
    PASIEN ||--o{ KUNJUNGAN : "melakukan"
    DOKTER ||--o{ KUNJUNGAN : "menangani"
    JADWAL_PRAKTIK ||--o{ KUNJUNGAN : "menjadi jadwal"
    KUNJUNGAN ||--o{ KUNJUNGAN_TINDAKAN : "memiliki"
    TINDAKAN_MEDIS ||--o{ KUNJUNGAN_TINDAKAN : "diberikan pada (M:N)"
    KUNJUNGAN ||--o| RESEP : "menghasilkan (1:1)"
    RESEP ||--o{ DETAIL_RESEP : "memuat"
    OBAT ||--o{ DETAIL_RESEP : "diresepkan pada (M:N)"
    KUNJUNGAN ||--o| TAGIHAN : "menagih (1:1)"
```
