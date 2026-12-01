# LaundryTrack — Database

Folder ini berisi skema database MySQL untuk aplikasi LaundryTrack.

## Isi Folder

| File | Deskripsi |
|---|---|
| `laundrytrack.sql` | Skrip SQL lengkap: membuat database, 5 tabel, foreign key, index, dan data seed. |
| `database_structure.md` | Dokumentasi detail setiap tabel, kolom, relasi, dan aturan integritas. |
| `README.md` | Panduan impor database dan verifikasi. |

## Cara Impor

### Opsi 1 — phpMyAdmin

1. Jalankan Apache dan MySQL dari XAMPP/Laragon.
2. Buka `http://localhost/phpmyadmin`.
3. Klik tab **Import**.
4. Pilih file `laundrytrack.sql`.
5. Klik **Go / Kirim**.
6. Database `laundrytrack` otomatis dibuat beserta seluruh tabel dan data seed.

> File sudah memuat `CREATE DATABASE IF NOT EXISTS laundrytrack`, jadi tidak perlu membuat database manual.

### Opsi 2 — MySQL CLI

```bash
mysql -u root -p < laundrytrack.sql
```

Atau di dalam shell MySQL:

```sql
SOURCE C:/path/ke/LaundryTrack/database/laundrytrack.sql;
```

### Opsi 3 — Laravel Migration (disarankan untuk pengembangan)

Skema yang sama tersedia sebagai migration di `api/database/migrations`. Gunakan:

```bash
cd api
php artisan migrate:fresh --seed
```

Kedua jalur (SQL manual dan migration) menghasilkan struktur tabel yang identik.

## Verifikasi

```sql
USE laundrytrack;
SHOW TABLES;
-- users, services, orders, order_details, order_status_histories

SELECT * FROM services;
SELECT COUNT(*) FROM users;
```

## Akun Seed

| Role | Email | Password |
|---|---|---|
| Admin | `admin@laundrytrack.com` | `password` |
| Customer | `customer@laundrytrack.com` | `password` |

## Konfigurasi Koneksi Laravel

Sesuaikan `api/.env`:

```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=laundrytrack
DB_USERNAME=root
DB_PASSWORD=
```

## Catatan

- Jangan menggunakan `DROP DATABASE` pada data produksi.
- Untuk reset total saat pengembangan: `php artisan migrate:fresh --seed`.
- Semua tabel memakai `InnoDB` dan `utf8mb4` agar mendukung karakter Indonesia dan foreign key.
