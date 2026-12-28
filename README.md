# PostgreSQL 18 - Docker Setup

PostgreSQL 18 server berjalan di Docker, bind ke `127.0.0.1:5432` (localhost only).

## Struktur Folder

```
postgres/
├── docker-compose.yml
├── .env                  # konfigurasi database (jangan di-commit)
├── .env.example          # template konfigurasi
├── initdb/               # script SQL/SH yang dijalankan saat pertama kali start
├── sh/                   # utility scripts (backup, restore, connect, db-info)
├── data/                 # data PostgreSQL, mount ke /var/lib/postgresql (auto-generated, gitignored)
├── backup/               # hasil backup (gitignored)
└── database-backup/      # file SQL untuk batch restore (gitignored)
```

---

## Menjalankan Pertama Kali

### 1. Buat file `.env`

```bash
cp .env.example .env
```

Edit `.env` sesuai kebutuhan:

```env
POSTGRES_PASSWORD=passwordkamu
POSTGRES_DB=app_database
POSTGRES_USER=userkamu
```

### 2. Jalankan container

```bash
docker compose up -d
```

### 3. Cek apakah sudah berjalan

```bash
docker compose ps
```

Output yang diharapkan:

```
NAME              IMAGE         COMMAND                  SERVICE    STATUS
postgres-server   postgres:18   "docker-entrypoint.s…"   postgres   Up ... (healthy)
```

### 4. Cek log jika ada masalah

```bash
docker compose logs -f postgres
```

### 5. (Opsional) Init script otomatis

Taruh file `.sql` atau `.sh` di folder `initdb/`. File ini **hanya dijalankan sekali** saat pertama kali container start dengan data kosong.

Contoh `initdb/01-create-extensions.sql`:

```sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
```

> Urutan eksekusi berdasarkan nama file (alfabet), jadi gunakan prefix angka: `01-`, `02-`, dst.

---

## Operasi Sehari-hari

### Start / Stop / Restart

```bash
docker compose up -d        # start
docker compose down          # stop (data tetap aman di ./data)
docker compose restart       # restart
```

### Lihat Log

```bash
docker compose logs -f postgres          # follow log
docker compose logs --tail 100 postgres  # 100 baris terakhir
```

### Lihat Info Database

```bash
sh sh/db-info.sh
```

Menampilkan: daftar database, jumlah tabel, ukuran database, versi PostgreSQL, dan status container.

---

## Akses Terminal (psql)

### Via script (dari host)

```bash
sh sh/connect.sh             # login sebagai POSTGRES_USER
sh sh/connect.sh postgres    # login sebagai user lain
```

### Via psql langsung (dari host)

Pastikan `psql` client sudah terinstall di host:

```bash
# Install psql client (Debian/Ubuntu)
sudo apt install postgresql-client

# Connect
psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d app_database
```

### Via docker exec (masuk ke dalam container)

```bash
# Masuk ke bash container
docker exec -it postgres-server bash

# Atau langsung masuk psql di dalam container
docker exec -it postgres-server psql -U fajarsiagian -d app_database
```

---

## Akses via DBeaver

1. Buka DBeaver → **Database** → **New Database Connection**
2. Pilih **PostgreSQL**
3. Isi connection:

| Field    | Value         |
|----------|---------------|
| Host     | `127.0.0.1`   |
| Port     | `5432`        |
| Database | `app_database`|
| Username | *(lihat .env)*|
| Password | *(lihat .env)*|

4. Klik **Test Connection** → pastikan "Connected"
5. Klik **Finish**

> Jika diminta download driver, klik **Download** dan tunggu selesai.

---

## Akses via pgAdmin

### Opsi 1: pgAdmin Desktop

1. Buka pgAdmin → klik kanan **Servers** → **Register** → **Server**
2. Tab **General**: beri nama, misal `Local Docker`
3. Tab **Connection**:

| Field              | Value         |
|--------------------|---------------|
| Host name/address  | `127.0.0.1`   |
| Port               | `5432`        |
| Maintenance database | `app_database` |
| Username           | *(lihat .env)*|
| Password           | *(lihat .env)*|

4. Centang **Save password**
5. Klik **Save**

### Opsi 2: pgAdmin via Docker (opsional)

Jika belum install pgAdmin, bisa tambahkan service ini di `docker-compose.yml`:

```yaml
  pgadmin:
    image: dpage/pgadmin4
    container_name: pgadmin
    restart: unless-stopped
    environment:
      PGADMIN_DEFAULT_EMAIL: admin@admin.com
      PGADMIN_DEFAULT_PASSWORD: admin
    ports:
      - "127.0.0.1:5050:80"
    networks:
      - postgres-network
```

Lalu akses `http://127.0.0.1:5050`, login, dan tambahkan server dengan host `postgres` (nama service, bukan IP) port `5432`.

---

## Backup

### Backup satu database

```bash
sh sh/backup.sh              # output ke ./backup/
sh sh/backup.sh /tmp/mybackup  # output ke folder custom
```

Hasil: `backup_app_database_20260211_143000.sql.gz`

### Backup manual via pg_dump

```bash
# Dari host (perlu postgresql-client)
PGPASSWORD=passwordkamu pg_dump -h 127.0.0.1 -p 5432 -U fajarsiagian \
    --no-owner --no-privileges app_database > backup.sql

# Dari dalam container
docker exec -t postgres-server pg_dump -U fajarsiagian app_database > backup.sql
```

### Backup semua database

```bash
docker exec -t postgres-server pg_dumpall -U fajarsiagian > all_databases.sql
```

---

## Restore

### Restore satu file SQL

```bash
sh sh/restore.sh backup/backup_app_database_20260211_143000.sql.gz
sh sh/restore.sh database-backup/mydump.sql
```

Script mendukung file `.sql` dan `.sql.gz`.

### Restore manual via psql

```bash
# File .sql
PGPASSWORD=passwordkamu psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d app_database < backup.sql

# File .sql.gz
gunzip -c backup.sql.gz | PGPASSWORD=passwordkamu psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d app_database
```

### Batch restore (semua file ke satu database)

Taruh file SQL di `database-backup/`, lalu:

```bash
sh sh/restore-all.sh
```

### Batch restore (setiap file jadi database terpisah)

Taruh file SQL dengan format nama `dump-<nama_db>-<timestamp>.sql` di `database-backup/`, lalu:

```bash
sh sh/restore-all-databases.sh
```

Restore berhenti pada error SQL pertama di setiap file. Jika satu file gagal, batch tetap memproses file berikutnya dan mengembalikan status gagal. Perubahan yang sudah diterapkan tidak dibatalkan otomatis.

---

## Membuat Database Baru untuk Project

### Quick Command

```bash
# Login sebagai superuser
PGPASSWORD=tekanenter8x psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d postgres
```

Lalu jalankan SQL berikut (ganti nama database & user sesuai project):

```sql
-- 1. Buat database
CREATE DATABASE nama_project;

-- 2. (Opsional) Buat user khusus untuk project
CREATE USER nama_project_user WITH PASSWORD 'passwordnya';

-- 3. Berikan akses penuh ke database tersebut
GRANT ALL PRIVILEGES ON DATABASE nama_project TO nama_project_user;

-- 4. Berikan akses ke schema public (wajib di PG15+)
\c nama_project
GRANT ALL ON SCHEMA public TO nama_project_user;
```

> Bisa juga pakai superuser `fajarsiagian` untuk semua project (tanpa step 2-4), tapi user terpisah lebih aman — setiap project hanya bisa akses database-nya sendiri.

### Contoh per Framework

#### Golang

```bash
# Buat database
PGPASSWORD=tekanenter8x psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d postgres \
  -c "CREATE DATABASE myapp_go;"
```

Connection string di project Golang:

```go
// database/sql + lib/pq
dsn := "host=127.0.0.1 port=5432 user=fajarsiagian password=tekanenter8x dbname=myapp_go sslmode=disable timezone=Asia/Jakarta"

// atau format URL (GORM, pgx, dll)
dsn := "postgres://fajarsiagian:tekanenter8x@127.0.0.1:5432/myapp_go?sslmode=disable&TimeZone=Asia/Jakarta"
```

`.env` di project Golang:

```env
DB_HOST=127.0.0.1
DB_PORT=5432
DB_USER=fajarsiagian
DB_PASSWORD=tekanenter8x
DB_NAME=myapp_go
DB_SSLMODE=disable
DB_TIMEZONE=Asia/Jakarta
```

---

#### Laravel

```bash
# Buat database
PGPASSWORD=tekanenter8x psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d postgres \
  -c "CREATE DATABASE myapp_laravel;"
```

`.env` di project Laravel:

```env
DB_CONNECTION=pgsql
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=myapp_laravel
DB_USERNAME=fajarsiagian
DB_PASSWORD=tekanenter8x
```

Lalu jalankan migration:

```bash
php artisan migrate
```

---

#### NestJS (TypeORM / Prisma)

```bash
# Buat database
PGPASSWORD=tekanenter8x psql -h 127.0.0.1 -p 5432 -U fajarsiagian -d postgres \
  -c "CREATE DATABASE myapp_nestjs;"
```

**TypeORM** — `.env` di project NestJS:

```env
DB_TYPE=postgres
DB_HOST=127.0.0.1
DB_PORT=5432
DB_USERNAME=fajarsiagian
DB_PASSWORD=tekanenter8x
DB_DATABASE=myapp_nestjs
```

**Prisma** — `DATABASE_URL` di `.env`:

```env
DATABASE_URL="postgresql://fajarsiagian:tekanenter8x@127.0.0.1:5432/myapp_nestjs?schema=public"
```

Lalu jalankan migration:

```bash
# TypeORM
npx typeorm migration:run

# Prisma
npx prisma migrate dev
```

---

### Tips

- **Naming convention**: gunakan prefix/suffix project, misal `myapp_go`, `myapp_laravel`, `myapp_nestjs`
- **Cek daftar database**: `sh sh/db-info.sh` atau `\l` di dalam psql
- **Hapus database**: `DROP DATABASE nama_project;` (hati-hati, tidak bisa di-undo)
- **Jika project pakai Docker juga** (misal Laravel Sail), gunakan `host.docker.internal` sebagai host, bukan `127.0.0.1`, atau hubungkan ke network `postgres-network`

---

## Catatan Penting

- Port hanya bind ke `127.0.0.1` — tidak bisa diakses dari luar server. Jika butuh akses remote, ubah ke `0.0.0.0:5432:5432` (pastikan firewall dikonfigurasi).
- Data tersimpan di `./data/`. PG18 otomatis membuat subdirectory `18/docker/` di dalamnya. Selama folder ini tidak dihapus, `docker compose down` dan `docker compose up -d` tidak akan menghapus data.
- Script di `initdb/` **hanya jalan sekali** saat data masih kosong. Kalau mau jalankan ulang, hapus folder `./data/` lalu `docker compose up -d` (data akan hilang!).
- PG18+ mount ke `/var/lib/postgresql` (bukan `/var/lib/postgresql/data`). Ini agar `pg_upgrade --link` bisa bekerja lintas versi.
- `shm_size: 256mb` sudah diset untuk mencegah error shared memory dari PostgreSQL.
