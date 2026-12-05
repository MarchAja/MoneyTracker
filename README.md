# MoneyTracker

Aplikasi Android untuk mencatat keuangan pribadi dalam Rupiah. Berjalan offline: tidak ada akun, server, iklan, atau analitik, dan build rilisnya tidak meminta izin internet.

## Fitur

- Catat pengeluaran, pemasukan, dan transfer antar dompet. Pengeluaran biasa cukup tiga langkah.
- Dompet dan kategori bisa ditambah, diubah, diurutkan, dan diarsipkan.
- Riwayat per bulan dengan diagram harian dan filter dompet atau kategori.
- Ringkasan bulanan dengan diagram donat per kategori.
- Draf transaksi dari notifikasi bank atau e-wallet (opsional, mati secara bawaan).
- Backup dan pulihkan (JSON) serta ekspor CSV.
- Kunci aplikasi dengan sidik jari atau PIN ponsel (opsional).

## Privasi

- Data disimpan di penyimpanan privat aplikasi. Sistem backup bawaan Android dapat ikut mencadangkannya, sesuai pengaturan ponsel.
- Akses notifikasi Android membuka **semua** notifikasi ke aplikasi. MoneyTracker hanya memproses aplikasi yang kamu pilih, membuang pesan OTP, dan tidak mengirim apa pun keluar ponsel.
- Berkas backup dan CSV **tidak terenkripsi**. Simpan di tempat aman.
- Kunci aplikasi mencegah orang mengintip, tetapi tidak mengenkripsi database.

## Batasan

- Pembaca notifikasi bersifat umum (nominal "Rp" dan kata kunci). Belum diuji dengan notifikasi asli dari bank atau e-wallet, jadi periksa setiap draf sebelum disimpan.
- Hanya Android dan hanya Rupiah.
- Baru diuji di emulator.

## Menjalankan dari kode

Butuh Flutter 3.50 atau lebih baru dan Android SDK.

```bash
flutter pub get
```

```bash
flutter run
```

Pemeriksaan:

```bash
flutter analyze && flutter test
```

Setelah mengubah `lib/data/tables.drift`, buat ulang kode database:

```bash
dart run build_runner build
```

## Build rilis

Buat kunci penandatanganan sendiri dan simpan **di luar** folder proyek:

```bash
keytool -genkeypair -v -keystore ~/moneytracker.jks -keyalg RSA -keysize 2048 -validity 10000 -alias moneytracker
```

Lalu buat `android/key.properties` (sudah diabaikan git):

```properties
storeFile=/lokasi/lengkap/moneytracker.jks
storePassword=...
keyAlias=moneytracker
keyPassword=...
```

```bash
flutter build apk --release
```

Tanpa `key.properties`, build rilis ditandatangani dengan kunci debug: cukup untuk mencoba, bukan untuk dibagikan. Mengganti kunci berarti aplikasi lama harus dicopot dulu, dan datanya ikut terhapus, jadi backup sebelum itu.

## Struktur

| Folder | Isi |
|---|---|
| `lib/data` | Tabel dan query (drift/SQLite) |
| `lib/screens`, `lib/widgets` | Tampilan |
| `lib/capture` | Pengurai notifikasi |
| `lib/util` | Format Rupiah, backup, jembatan ke Android |
| `android/app/src/main/kotlin` | Layanan pembaca notifikasi |

Rancangan lengkap ada di [RANCANGAN.md](RANCANGAN.md).

## Hak cipta

© 2026 [MarchAja](https://github.com/MarchAja). Belum ada lisensi; semua hak dilindungi.
