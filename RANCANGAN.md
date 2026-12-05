# Rancangan MoneyTracker

Aplikasi mobile pencatatan keuangan pribadi. Dokumen ini rancangan, belum ada kode.
Tanda **[Asumsi]** berarti dipilih tanpa konfirmasi pengguna (lihat bagian 8).

> **Perubahan setelah 1.0.0 (2026-12-05):** fitur dompet, saldo, dan transfer dihapus dari tampilan atas permintaan pengguna. Beranda menampilkan total pemasukan dan pengeluaran. Tabel database tidak diubah. Bagian dompet di bawah menggambarkan rancangan awal.

## 1. Tujuan dan target pengguna

**Tujuan:** mencatat transaksi dalam hitungan detik, lalu menjawab tiga pertanyaan: uang saya sekarang berapa, bulan ini habis berapa, dan habis untuk apa.

**[Asumsi]** Target pengguna:
- Satu orang per perangkat, berbahasa Indonesia, mata uang Rupiah saja.
- Punya beberapa "dompet": tunai, rekening bank, e-wallet.
- Mencatat manual atau dari notifikasi, sering sambil berdiri di kasir, kadang tanpa internet.

**Ukuran berhasil:** pengeluaran biasa tercatat dalam 3 langkah (buka form, ketik nominal, pilih kategori), kira-kira di bawah 5 detik.

## 2. Fitur MVP vs nanti

**MVP**
- Catat pemasukan, pengeluaran, dan transfer antar dompet.
- Baca notifikasi transaksi bank/e-wallet menjadi **draf** yang dikonfirmasi pengguna (lihat "Alur notifikasi").
- Ubah dan hapus transaksi (hapus bisa diurungkan).
- Dompet: tambah, ubah, arsipkan, saldo awal.
- Kategori: bawaan, bisa ditambah, diubah, diarsipkan.
- Riwayat per bulan, dengan filter dompet dan kategori.
- Ringkasan bulan: total masuk, total keluar, selisih, pengeluaran per kategori.
- Backup dan pulihkan (JSON), ekspor CSV.
- Kunci aplikasi opsional (biometrik atau PIN perangkat).
- Berjalan penuh secara offline.

**Nanti** (dikerjakan hanya jika pemakaian nyata menunjukkan perlu)
- Anggaran per kategori dan peringatannya.
- Transaksi berulang (gaji, langganan) dan pengingat catat harian.
- Widget layar utama atau pintasan "catat cepat".
- Grafik tren antar bulan, pencarian teks.
- Rekonsiliasi saldo ("sesuaikan saldo" tanpa mengotori laporan).
- Utang/piutang, tabungan bertujuan, kartu kredit.
- Foto struk, OCR, impor CSV atau mutasi bank.
- Sinkronisasi cloud, multi-perangkat, berbagi dompet.
- Backup terenkripsi, backup otomatis terjadwal.
- Mata uang lain, bahasa lain.

**Tidak dibuat di MVP:** backend, akun/login, analitik, iklan.

## 3. Platform dan stack

**Flutter, untuk Android (platform dikonfirmasi pengguna), data di SQLite lewat `drift`.**

| Bagian | Pilihan | Alasan |
|---|---|---|
| Framework | Flutter (Dart) | Bisa dikembangkan di Mac; iOS tetap mungkin nanti |
| Database | SQLite via `drift` | Penjumlahan dan filter cocok dengan SQL; query reaktif dan migrasi skema tersedia |
| State | `StatefulWidget` + `StreamBuilder` | Sumber kebenaran adalah database; belum perlu library state management |
| Navigasi | `Navigator` bawaan + bar navigasi bawah | Layarnya sedikit |
| Animasi | Bawaan Flutter + `flutter_animate` | Gerakan halus; dimatikan bila pengguna mengurangi gerakan |
| Diagram | `fl_chart` | Donat dan batang beranimasi |
| UI | Material 3 | Komponen dan aksesibilitas bawaan |
| Format angka/tanggal | `intl` (locale `id_ID`) | Pemisah ribuan dan nama bulan Indonesia |
| Kunci aplikasi | `local_auth` | Memakai biometrik/PIN milik sistem |
| Baca notifikasi | `NotificationListenerService` (Kotlin, di dalam proyek) | Satu-satunya bagian native; harus tetap menerima saat aplikasi tertutup |
| Berkas backup | `file_picker` | Memakai dialog simpan dan pilih berkas milik sistem |

Versi tiap paket dipilih dan status pemeliharaannya dicek saat proyek dibuat.

**Lingkup platform:** hanya Android. iOS tidak dikerjakan atau diuji di MVP.

**Kondisi Mac saat dirancang:** `flutter`, `dart`, dan `adb` tidak ada di PATH; Xcode tidak ditemukan di `/Applications`. Toolchain perlu dipasang di tahap 0.

**Struktur secukupnya:** tiga bagian saja, yaitu `data` (tabel dan query), `screens`, dan `util` (format Rupiah, tanggal, backup). Tanpa lapisan repository/use case tambahan.

## 4. Layar dan alur

Navigasi bawah: **Beranda**, **Riwayat**, **Ringkasan**, **Pengaturan**. Tombol **+ Catat** selalu terlihat di Beranda dan Riwayat.

| Layar | Isi |
|---|---|
| Beranda | Total saldo, saldo per dompet, masuk/keluar bulan ini, transaksi terakhir |
| Catat/Ubah | Jenis, nominal, kategori, dompet, tanggal, catatan |
| Riwayat | Diagram batang pengeluaran harian, daftar per hari, pindah bulan, filter dompet/kategori |
| Ringkasan | Total bulan, diagram donat per kategori, daftar kategori sebagai keterangan |
| Pengaturan | Dompet, kategori, baca notifikasi, kunci aplikasi, backup/pulihkan, ekspor CSV, hak cipta |
| Kelola dompet / kategori | Tambah, ubah, urutkan, arsipkan |
| Layar kunci | Muncul bila kunci aktif |

### Alur utama: catat pengeluaran

1. Ketuk **+ Catat**. Form terbuka dengan keypad angka langsung aktif, jenis **Pengeluaran**, tanggal hari ini, dompet yang terakhir dipakai.
2. Ketik nominal. Ada tombol `000`; angka tampil terformat (`Rp25.000`).
3. Ketuk satu kategori. **Transaksi langsung tersimpan**, form tertutup, muncul pesan "Tersimpan" dengan tombol **Urungkan**.

Aturan pendukung:
- Dompet, tanggal, dan catatan opsional diubah sebelum mengetuk kategori.
- Kategori yang sering dipakai muncul lebih dulu, tetapi urutannya baru berubah saat form dibuka lagi.
- Mengetuk kategori saat nominal 0 tidak menyimpan, hanya menyorot nominal.
- Mode ubah memakai tombol **Simpan** biasa, tidak simpan otomatis.

### Alur lain
- **Pemasukan:** sama, ganti jenis di atas form.
- **Transfer:** pilih jenis Transfer, isi nominal, dompet asal dan tujuan, ketuk **Simpan**. Biaya admin dicatat sebagai pengeluaran terpisah.
- **Pertama kali dibuka:** buat minimal satu dompet beserta saldo awal (default "Tunai"), lalu masuk Beranda. Kategori bawaan sudah terisi.

### Alur notifikasi
1. Pengguna mengaktifkan fitur di Pengaturan, memberi **Akses notifikasi** di pengaturan Android, lalu memilih aplikasi yang dibaca dan dompet pasangannya. Default: mati, tanpa aplikasi terpilih.
2. Notifikasi dari aplikasi terpilih diurai di perangkat: nominal, arah (masuk/keluar), waktu. Notifikasi lain langsung diabaikan.
3. Hasilnya masuk daftar **Perlu dikonfirmasi** di Beranda. Pengguna memilih kategori (atau menolak); baru setelah itu menjadi transaksi dan memengaruhi saldo.
4. Pembaca bersifat umum (nominal Rp dan kata kunci), belum ada pola per bank. Bila arahnya tidak jelas, pengguna yang memilih. Notifikasi kembar tidak membuat draf kedua. Top up antar dompet sendiri bisa diubah jadi satu transfer.

Batasan:
- Pola tiap bank/e-wallet berbeda dan bisa berubah sewaktu-waktu. Perlu contoh notifikasi asli (nomor rekening disamarkan) dari aplikasi yang dipakai.
- Transaksi tanpa notifikasi aplikasi (hanya SMS/email, atau notifikasi dimatikan) tidak terbaca. Catat manual tetap ada.
- Penghemat baterai di sebagian ponsel bisa menghentikan layanan. Pada APK yang dipasang di luar toko, Android bisa meminta "izinkan setelan terbatas" lebih dulu. Keduanya diuji di ponsel asli.

**Aksesibilitas:** target sentuh cukup besar, label untuk pembaca layar, mendukung ukuran teks sistem, masuk/keluar dibedakan dengan tanda +/- dan bukan warna saja, tema gelap sebagai tampilan MVP.

## Desain visual (disetujui pengguna)

Acuan: https://claude.ai/artifact/GJzgf62ASgL2uYiLetPk7S

- Mode gelap, aksen hijau toska, huruf Plus Jakarta Sans (dibundel dalam aplikasi, tidak diunduh saat jalan).
- Kartu berlapis dengan gradasi dan bayangan, ikon garis pada dompet, kategori, dan navigasi.
- Pemasukan biru, pengeluaran oranye, selalu disertai tanda +/-.
- Hak cipta di bawah Pengaturan: "© 2026 MarchAja", github.com/MarchAja. Tautan dibuka di browser, jadi aplikasi tetap tanpa izin internet.

## 5. Model data

### Nominal Rupiah
- Disimpan sebagai **integer dalam Rupiah utuh** (`25000`). Tidak pernah `double`/`float`. Sen tidak dipakai.
- `amount` selalu **positif**; arah ditentukan oleh `type`.
- Batas input **[Asumsi]** Rp999.999.999.999 per transaksi, agar salah ketik tertangkap dan penjumlahan jauh dari batas integer 64-bit.
- Format `Rp1.250.000` hanya untuk tampilan; yang disimpan dan diekspor tetap angka polos.

### Tabel

**wallets**
| Kolom | Tipe | Aturan |
|---|---|---|
| id | integer | primary key |
| name | text | wajib |
| kind | text | `cash` / `bank` / `ewallet` |
| initial_balance | integer | default 0, boleh negatif |
| sort_order | integer | |
| archived | boolean | default false |

**categories**
| Kolom | Tipe | Aturan |
|---|---|---|
| id | integer | primary key |
| name | text | wajib |
| type | text | `income` / `expense` |
| icon | text | nama ikon |
| sort_order | integer | |
| archived | boolean | default false |

**transactions**
| Kolom | Tipe | Aturan |
|---|---|---|
| id | integer | primary key |
| type | text | `income` / `expense` / `transfer` |
| amount | integer | > 0 |
| wallet_id | integer | foreign key; dompet asal bila transfer |
| to_wallet_id | integer? | hanya untuk transfer |
| category_id | integer? | hanya untuk income/expense |
| date | text | tanggal lokal `YYYY-MM-DD` |
| note | text? | |
| created_at, updated_at | integer | waktu UTC |

**notification_drafts**
| Kolom | Tipe | Aturan |
|---|---|---|
| id | integer | primary key |
| source_app | text | nama paket aplikasi pengirim |
| dedup_key | text | unik, mencegah draf kembar |
| type | text? | `income` / `expense`, kosong bila arahnya tidak jelas |
| amount | integer | > 0 |
| posted_at | integer | waktu UTC |
| raw_text | text | dikosongkan setelah dikonfirmasi/ditolak |
| status | text | `pending` / `accepted` / `rejected` |

Pasangan aplikasi dan dompet disimpan di pengaturan. Draf tidak ikut backup JSON maupun hitungan saldo.

`date` disimpan sebagai tanggal kalender agar transaksi tidak pindah hari atau bulan ketika zona waktu berubah (WIB/WITA/WIT).

### Aturan integritas
Dijaga dengan constraint database (`CHECK`, foreign key aktif) dan validasi form:
- Transfer: `to_wallet_id` terisi, berbeda dari `wallet_id`, `category_id` kosong.
- Income/expense: `category_id` terisi, `to_wallet_id` kosong, jenis kategori sama dengan jenis transaksi.
- Dompet dan kategori yang sudah dipakai tidak dihapus, hanya diarsipkan.

### Transfer
Satu transfer adalah **satu baris** dengan dompet asal dan tujuan. Tidak mungkin tersimpan separuh, dan saat diubah atau dihapus kedua dompet ikut benar. Transfer **tidak** dihitung sebagai pemasukan atau pengeluaran.

### Perhitungan saldo

```
saldo(dompet) = initial_balance
              + total income  dengan wallet_id    = dompet
              - total expense dengan wallet_id    = dompet
              - total transfer dengan wallet_id    = dompet
              + total transfer dengan to_wallet_id = dompet
```

- Saldo **dihitung dari transaksi**, tidak disimpan sebagai kolom, sehingga tidak bisa melenceng. Cache baru dipertimbangkan jika terbukti lambat.
- Total saldo = jumlah saldo semua dompet, termasuk yang diarsipkan bila saldonya bukan 0. Saat mengarsipkan dompet bersaldo, tampilkan peringatan.
- Saldo negatif diperbolehkan dan ditampilkan jelas.
- Transaksi bertanggal masa depan ditolak di MVP agar saldo "sekarang" tidak rancu.

## 6. Penyimpanan, backup, keamanan

### Penyimpanan
- SQLite di penyimpanan privat aplikasi. Tidak ada server.
- Setiap perubahan skema punya migrasi yang diuji dengan data dari skema lama.

### Backup dan ekspor
- **Backup (JSON):** seluruh dompet, kategori, transaksi, plus `format_version` dan waktu pembuatan. Pengguna memilih tujuan simpan lewat dialog sistem.
- **Pulihkan:** mengganti seluruh data (tanpa penggabungan). Urutan: validasi berkas penuh, tampilkan jumlah isi dan minta konfirmasi, simpan salinan data saat ini, lalu tulis dalam satu transaksi database. Gagal di tengah berarti data lama tetap utuh.
- Berkas dari versi format yang lebih baru atau berisi data tidak valid ditolak dengan pesan jelas.
- **Ekspor CSV:** untuk dibuka di spreadsheet, bukan untuk pemulihan. Teks yang diawali `=`, `+`, `-`, `@` dinetralkan agar tidak dijalankan sebagai rumus.
- Beranda mengingatkan jika backup terakhir sudah lebih dari 30 hari **[Asumsi]**.
- **Risiko utama:** ponsel hilang atau aplikasi dihapus tanpa backup berarti data hilang.
- **[Asumsi]** Backup bawaan sistem (Android) dibiarkan ikut mencadangkan data. Perilakunya diverifikasi di perangkat asli; jangan dijanjikan ke pengguna sebelum itu.

### Keamanan dan privasi
- Mengandalkan sandbox aplikasi dan enkripsi perangkat; pengguna disarankan memakai kunci layar.
- Kunci aplikasi opsional lewat autentikasi sistem, aktif saat dibuka dan setelah beberapa saat di latar belakang. Aplikasi tidak menyimpan PIN sendiri. Ini mencegah orang mengintip, **bukan** mengenkripsi database.
- Isi layar disembunyikan di daftar aplikasi terbaru bila kunci aktif.
- Rilis Android tanpa izin internet (diperiksa pada hasil build rilis). Tanpa analitik atau pelacak.
- Nominal dan catatan tidak ditulis ke log.
- Akses notifikasi memungkinkan aplikasi melihat **semua** notifikasi. Karena itu hanya aplikasi terpilih yang diproses, yang lain tidak disimpan atau dicatat di log, OTP tidak disimpan, dan tidak ada data yang dikirim keluar.
- Berkas backup dan CSV **tidak terenkripsi**; tampilkan peringatan sebelum diekspor.
- Enkripsi database ditunda: menambah pengelolaan kunci dan risiko data tidak bisa dibuka.

## 7. Tahapan pengerjaan

| Tahap | Isi | Selesai bila |
|---|---|---|
| 0. Persiapan | Konfirmasi bagian 8, pasang toolchain, buat proyek, inisialisasi git | Aplikasi kosong jalan di ponsel asli atau emulator |
| 1. Data | Tabel, constraint, data awal, query saldo, format Rupiah | Uji otomatis lolos: saldo (termasuk transfer, ubah, hapus), data tidak valid ditolak, format angka |
| 2. Catat cepat | Form, keypad, kategori, Urungkan, pembuatan dompet pertama | Pengeluaran tercatat dalam 3 langkah; data tetap ada setelah aplikasi ditutup paksa |
| 3. Beranda dan Riwayat | Saldo, daftar, ubah/hapus, transfer, kelola dompet dan kategori | Saldo di layar cocok dengan hitungan manual pada data contoh |
| 3b. Notifikasi | Layanan pembaca, pola per aplikasi, daftar konfirmasi | Contoh notifikasi asli terurai benar di uji otomatis; di ponsel asli draf muncul saat aplikasi tertutup |
| 4. Ringkasan | Total bulan dan per kategori | Jumlah per kategori sama dengan total; transfer tidak terhitung; batas bulan benar |
| 5. Backup dan kunci | JSON, pulihkan, CSV, kunci aplikasi | Backup lalu pulihkan di instalasi bersih menghasilkan data identik; berkas rusak tidak mengubah data |
| 6. Uji pakai | Aksesibilitas, mode gelap, kinerja, ikon, build rilis | Dipakai harian 1-2 minggu tanpa crash atau selisih saldo; lancar dengan 10.000 transaksi contoh |

Aturan rilis: simpan kunci penandatanganan Android di tempat aman dan di luar git.

## 8. Keputusan yang perlu dikonfirmasi

| No | Pertanyaan | Default bila tidak dijawab |
|---|---|---|
| 1 | Ponsel yang dipakai? | **Terjawab: Android** |
| 2 | Dipakai sendiri atau akan dirilis ke toko aplikasi? | Dipakai sendiri dulu |
| 3 | Perlu sinkronisasi atau multi-perangkat sejak awal? | Tidak |
| 4 | Cukup Rupiah saja? | Ya |
| 5 | Apakah anggaran atau transaksi berulang wajib ada di versi pertama? | Tidak, masuk "nanti" |
| 6 | Kunci aplikasi perlu di versi pertama? | Ya, opsional dan mati secara default |
| 7 | Data boleh ikut backup bawaan Android? | Ya, demi mencegah kehilangan data |
| 8 | Ada data lama (spreadsheet atau aplikasi lain) yang harus diimpor? | Tidak ada |
| 9 | Daftar kategori bawaan di bawah sudah sesuai? | Ya |
| 10 | Bank dan e-wallet apa yang dibaca notifikasinya? | **Terjawab:** BCA, SeaBank, Bank Jago, GoPay, ShopeePay, DANA, blu, OVO |

**Kategori bawaan [Asumsi]**
- Pengeluaran: Makan & Minum, Transportasi, Belanja, Tagihan, Pulsa & Internet, Kesehatan, Hiburan, Pendidikan, Sedekah/Donasi, Biaya Admin, Lainnya.
- Pemasukan: Gaji, Bonus, Usaha/Sampingan, Hadiah, Lainnya.

Catatan untuk pertanyaan 2: merilis ke toko aplikasi punya syarat akun developer, biaya, dan ketentuan yang perlu dicek ke sumber resmi saat itu.
