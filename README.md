# MoneyTracker

Aplikasi Android untuk mencatat keuangan pribadi dalam Rupiah. Berjalan offline: tidak ada akun, server, iklan, atau analitik, dan build rilisnya tidak meminta izin internet.

## Unduh

APK ada di halaman [Releases](https://github.com/MarchAja/MoneyTracker/releases). Kebanyakan HP memakai berkas `arm64-v8a`; HP 32-bit lama memakai `armeabi-v7a`. Butuh Android 7.0 atau lebih baru.

## Fitur

- Catat pengeluaran dan pemasukan. Form muncul sebagai pop up: isi nominal, pilih kategori, simpan.
- Beranda menampilkan total pemasukan dan total pengeluaran.
- Tarik ke bawah untuk memuat ulang.
- Split bill dan patungan: bagi tagihan atau kumpulkan uang, lalu tandai siapa yang sudah bayar.
- Bayar terpisah: satu pengeluaran dari dua sumber uang.
- Kategori bisa ditambah, diubah, diurutkan, dan diarsipkan.
- Riwayat per bulan dengan diagram harian dan filter kategori.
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

Buat kunci penandatanganan sendiri. Skrip ini menanyakan kata sandi, menyimpan kunci di `~/moneytracker.jks` (di luar proyek), dan menulis `android/key.properties` (sudah diabaikan git):

```bash
bash tool/buat-kunci.sh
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

## Ikut berkontribusi

Baca [CONTRIBUTING.md](CONTRIBUTING.md) dan [tata tertib](CODE_OF_CONDUCT.md). Celah keamanan: lihat [SECURITY.md](SECURITY.md).

## Lisensi

[MIT](LICENSE) © 2026 [MarchAja](https://github.com/MarchAja).
