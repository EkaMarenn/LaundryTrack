Umbahno

Aplikasi manajemen dan pelacakan laundry berbasis web. Pelanggan dapat membuat pesanan dan memantau statusnya, sedangkan admin mengelola pesanan, layanan, pelanggan, pembayaran, dan melihat ringkasan pendapatan di dashboard.

Fitur:

**Pelanggan**
- Registrasi dan login
- Membuat pesanan berdasarkan layanan
- Memantau status pesanan secara bertahap
- Riwayat pesanan dan pembayaran

**Admin**
- Dashboard pendapatan (harian dan minggu berjalan)
- Kelola pesanan: input berat, konfirmasi, ubah status
- Kelola layanan dan harga per kg
- Kelola data pelanggan
- Pencatatan pembayaran (tunai / transfer)

**Alur status pesanan**
`Pesanan Diterima` → `Dicuci` → `Dikeringkan` → `Disetrika` → `Siap Diambil` → `Selesai`

Aturan alur:
- Pesanan baru hanya dapat diedit admin saat berstatus *Pesanan Diterima*. Setelah dikonfirmasi, tombol edit hilang.
- Pembayaran hanya dapat dilakukan setelah status *Siap Diambil*.

## Layanan

| Layanan | Harga per kg | Estimasi |
|---|---|---|
| Cuci Kering | Rp3.000 | 24 jam |
| Cuci Setrika | Rp5.000 | 48 jam |
| Setrika Saja | Rp4.000 | 48 jam |
| Cuci Satuan | Rp5.000 | 48 jam |
| Cuci Express | Rp10.000 | 12 jam |
| Selimut & Bed Cover | Rp15.000 | 48 jam |

## Teknologi

- Backend: Laravel (PHP 8.2) dengan autentikasi token (Laravel Sanctum)
- Database: MySQL / MariaDB (dikembangkan di MariaDB 10.4)
- Frontend: *(isi dengan teknologi frontend yang kamu pakai, misalnya Blade, Vue, atau React)*
- Lingkungan lokal: XAMPP

## Struktur Database

| Tabel | Fungsi |
|---|---|
| `users` | Akun admin dan pelanggan |
| `services` | Daftar layanan dan harga per kg |
| `orders` | Data pesanan (kode format `U-YYYYMMDD-XXXX`) |
| `order_details` | Rincian item per pesanan |
| `order_status_histories` | Riwayat perubahan status pesanan |
| `personal_access_tokens`, `sessions`, `cache`, `jobs`, dll. | Tabel bawaan Laravel |

Relasi utama: `orders` → `users` dan `services`; `order_details` dan `order_status_histories` → `orders`.

## Instalasi

### Prasyarat
- PHP 8.2 atau lebih baru
- Composer
- MySQL / MariaDB (contoh: XAMPP)
- Node.js dan npm *(jika frontend memerlukan build)*

### 1. Clone repository

```bash
git clone https://github.com/EkaMarenn/LaundryTrack.git
cd LaundryTrack
```

### 2. Install dependensi

```bash
composer install
npm install
```

### 3. Siapkan file environment

```bash
copy .env.example .env
php artisan key:generate
```

Lalu sesuaikan bagian database di `.env`:

```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=laundrytrack
DB_USERNAME=root
DB_PASSWORD=
```

### 4. Siapkan database

Pilih **salah satu** cara berikut.

**Opsi A: Impor file SQL (disarankan, data sudah lengkap)**

1. Jalankan MySQL/MariaDB (start di XAMPP).
2. Buka `http://localhost/phpmyadmin`.
3. Klik tab **Import**, pilih file `database/laundrytrack.sql` (atau lokasi file SQL di repository), lalu klik **Import**.

File SQL sudah berisi perintah `CREATE DATABASE` dan `USE laundrytrack`, jadi database dibuat otomatis. Jangan jalankan `php artisan migrate` setelah impor.

**Opsi B: Migrasi dan seeder**

Buat database kosong bernama `laundrytrack`, lalu:

```bash
php artisan migrate --seed
```

Seeder menghasilkan data pesanan dari 2024-01-01 sampai hari ini.

### 5. Jalankan aplikasi

```bash
php artisan serve
```

Buka `http://127.0.0.1:8000`.

## Akun Demo

| Peran | Email | Password |
|---|---|---|
| Admin | `admin@umbahno.com` | `admin123` |
| Pelanggan | `efrida@gmail.com` | `efrida123` |

Akun pelanggan lain: `dea`, `nadia`, `viola`, `pipit`, `mutiara`, `lika`, `shoffi`, `icha`, `anisa`, `efrida` (format `nama@gmail.com`).

## Catatan
- Data pesanan di database adalah data simulasi untuk keperluan demo.
