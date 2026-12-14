# Umbahno — Database Structure

Database: **MySQL 8.x** (kompatibel dengan MariaDB 10.4+)
Nama database: `Umbahno`
Engine: `InnoDB`, charset `utf8mb4`, collation `utf8mb4_unicode_ci`.

## Entity Relationship Diagram (ringkas)

```
users 1 â”€â”€â”€â”€ N orders 1 â”€â”€â”€â”€ N order_details
  â”‚                 â”‚
  â”‚                 â””â”€â”€â”€â”€ N order_status_histories
  â”‚                              â”‚
  â””â”€â”€â”€â”€ 1 â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”˜ (changed_by_id)

services 1 â”€â”€â”€â”€ N orders
```

Relasi utama:

| Relasi | Tipe | Keterangan |
|---|---|---|
| `users` -> `orders` | One-to-Many | Satu pelanggan dapat memiliki banyak pesanan. |
| `services` -> `orders` | One-to-Many | Satu layanan dapat dipakai oleh banyak pesanan. |
| `orders` -> `order_details` | One-to-Many | Satu pesanan memiliki rincian item cucian. |
| `orders` -> `order_status_histories` | One-to-Many | Setiap perubahan status dicatat sebagai riwayat. |
| `users` -> `order_status_histories` | One-to-Many (nullable) | Admin yang melakukan perubahan status. |

---

## 1. Tabel `users`

Menyimpan data pelanggan dan pegawai/admin. Kolom `role` membedakan hak akses.

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED | No | AUTO_INCREMENT | Primary key |
| `name` | VARCHAR(255) | No | — | Nama lengkap |
| `email` | VARCHAR(255) | No | — | Unik, dipakai untuk login |
| `email_verified_at` | TIMESTAMP | Yes | NULL | Standar Laravel |
| `password` | VARCHAR(255) | No | — | Hash bcrypt/argon |
| `role` | ENUM('customer','admin') | No | `customer` | Hak akses |
| `phone` | VARCHAR(20) | Yes | NULL | Nomor telepon |
| `address` | TEXT | Yes | NULL | Alamat |
| `remember_token` | VARCHAR(100) | Yes | NULL | Standar Laravel |
| `created_at` | TIMESTAMP | Yes | NULL | — |
| `updated_at` | TIMESTAMP | Yes | NULL | — |

**Index / Constraint**
- `PRIMARY KEY (id)`
- `UNIQUE (email)`

---

## 2. Tabel `services`

Katalog layanan laundry yang dikelola admin.

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED | No | AUTO_INCREMENT | Primary key |
| `name` | VARCHAR(255) | No | — | Nama layanan |
| `description` | TEXT | Yes | NULL | Deskripsi layanan |
| `price_per_kg` | DECIMAL(12,2) | No | 0.00 | Harga per kilogram (Rupiah) |
| `duration_hours` | INT UNSIGNED | No | 24 | Estimasi durasi (jam) |
| `is_available` | TINYINT(1) | No | 1 | Status ketersediaan |
| `created_at` | TIMESTAMP | Yes | NULL | — |
| `updated_at` | TIMESTAMP | Yes | NULL | — |

**Index / Constraint**
- `PRIMARY KEY (id)`

---

## 3. Tabel `orders`

Pesanan laundry. Memiliki nomor pesanan unik dan status siklus pencucian.

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED | No | AUTO_INCREMENT | Primary key |
| `order_number` | VARCHAR(50) | No | — | Unik, format `LT-YYYYMMDD-XXXX` |
| `user_id` | BIGINT UNSIGNED | No | — | FK -> `users.id` (pelanggan) |
| `service_id` | BIGINT UNSIGNED | No | — | FK -> `services.id` |
| `weight_kg` | DECIMAL(10,2) | Yes | NULL | Berat cucian (kg) — diisi admin setelah pesanan diterima |
| `notes` | TEXT | Yes | NULL | Catatan khusus |
| `status` | ENUM(...) | No | `order_received` | Status saat ini |
| `estimated_completion_at` | DATETIME | Yes | NULL | Estimasi selesai |
| `total_price` | DECIMAL(12,2) | Yes | NULL | Total harga (terisi saat admin mengisi berat) |
| `payment_method` | ENUM('cash','transfer') | Yes | NULL | Metode pembayaran: cash atau transfer |
| `payment_status` | ENUM('unpaid','paid') | No | `unpaid` | Status pembayaran |
| `paid_at` | DATETIME | Yes | NULL | Waktu pembayaran berhasil |
| `created_at` | TIMESTAMP | Yes | NULL | — |
| `updated_at` | TIMESTAMP | Yes | NULL | — |

Nilai `status`: `order_received`, `washing`, `drying`, `ironing`, `ready_for_pickup`, `completed`.

**Index / Constraint**
- `PRIMARY KEY (id)`
- `UNIQUE (order_number)`
- `INDEX (user_id)`, `INDEX (service_id)`, `INDEX (status)`
- `FOREIGN KEY (user_id) -> users(id) ON DELETE CASCADE`
- `FOREIGN KEY (service_id) -> services(id) ON DELETE RESTRICT`

> `ON DELETE RESTRICT` pada `service_id` mencegah layanan dihapus jika masih dipakai pesanan, menjaga integritas data.

---

## 4. Tabel `order_details`

Rincian item di dalam satu pesanan (misal: 2 selimut, 1 kaos).

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED | No | AUTO_INCREMENT | Primary key |
| `order_id` | BIGINT UNSIGNED | No | — | FK -> `orders.id` |
| `item_name` | VARCHAR(255) | No | — | Nama item |
| `quantity` | INT UNSIGNED | No | 1 | Jumlah item |
| `weight_kg` | DECIMAL(10,2) | No | 0.00 | Berat item |
| `price_per_kg` | DECIMAL(12,2) | No | 0.00 | Harga saat transaksi |
| `subtotal` | DECIMAL(12,2) | No | 0.00 | Hasil perhitungan |
| `created_at` | TIMESTAMP | Yes | NULL | — |
| `updated_at` | TIMESTAMP | Yes | NULL | — |

**Index / Constraint**
- `PRIMARY KEY (id)`
- `INDEX (order_id)`
- `FOREIGN KEY (order_id) -> orders(id) ON DELETE CASCADE`

---

## 5. Tabel `order_status_histories`

Audit trail perubahan status pesanan. Satu baris dicatat setiap kali status berubah.

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED | No | AUTO_INCREMENT | Primary key |
| `order_id` | BIGINT UNSIGNED | No | — | FK -> `orders.id` |
| `status` | ENUM(...) | No | — | Status yang ditetapkan |
| `changed_by_id` | BIGINT UNSIGNED | Yes | NULL | FK -> `users.id` (admin) |
| `notes` | TEXT | Yes | NULL | Catatan perubahan |
| `created_at` | TIMESTAMP | Yes | NULL | Waktu perubahan |

**Index / Constraint**
- `PRIMARY KEY (id)`
- `INDEX (order_id)`, `INDEX (status)`
- `FOREIGN KEY (order_id) -> orders(id) ON DELETE CASCADE`
- `FOREIGN KEY (changed_by_id) -> users(id) ON DELETE SET NULL`

> `ON DELETE SET NULL` mempertahankan riwayat status walau akun admin dihapus.

---

## Aturan Integritas Data

1. **Nomor pesanan unik** — dijamin oleh `UNIQUE (order_number)` dan generator di backend (prefix `LT-` + tanggal + urutan harian).
2. **Status hanya nilai valid** — dijaga oleh `ENUM` di database dan validasi `Rule::in()` di backend.
3. **Riwayat status tidak hilang** — `order_status_histories` memakai cascade hanya saat order dihapus; perubahan status selalu menambah baris baru.
4. **Total harga konsisten** — dihitung di backend saat admin mengisi berat: `weight_kg x price_per_kg` (dibulatkan 2 desimal), bukan dari input klien.
5. **Pelanggan terhubung ke pesanan** — `user_id` wajib dan divalidasi `exists:users,id`.
6. **Harga historis terjaga** — `order_details.price_per_kg` menyimpan harga saat transaksi agar perubahan harga layanan tidak mengubah nilai pesanan lama.
7. **Estimasi selesai** — dihitung dari `created_at + services.duration_hours` saat pesanan dibuat, dan dapat ditimpa admin.

## Akun Seed Default

| Role | Email | Password |
|---|---|---|
| Admin | `admin@Umbahno.com` | `password` |
| Customer | `customer@Umbahno.com` | `password` |

> Hash pada file SQL adalah bcrypt dari string `password`. Ganti password setelah login pertama pada penggunaan nyata.




