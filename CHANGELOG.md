# Catatan perubahan

## 1.2.1 (2026-12-05)

- Split bill dan patungan bisa dibuat tanpa peserta; peserta ditambahkan belakangan dengan nominal masing-masing, dan bisa dihapus.
- Pengeluaran bagianmu pada split bill ikut berubah saat teman ditambah atau dihapus.

## 1.2.0 (2026-12-05)

- Tarik layar ke bawah untuk memuat ulang, termasuk notifikasi yang baru masuk.
- Split bill: kamu membayar dulu, bagianmu dicatat sebagai pengeluaran, dan teman ditandai saat sudah mengganti.
- Patungan: kumpulkan uang untuk satu tujuan dan tandai siapa yang sudah setor.
- Bayar terpisah: satu pengeluaran dari dua sumber uang.
- Backup sekarang menyertakan patungan. Backup baru tidak bisa dipulihkan di versi 1.1.1 ke bawah.
- Pembayaran QRIS SeaBank, yang menulis nominal tanpa "Rp", sekarang menjadi draf.
- "Transfer ... ke kamu" (GoPay) dikenali sebagai pemasukan, bukan pengeluaran.
- "Top up saldo Rp..." (DANA) tidak lagi dibuang.
- "Pemasukan" dan "Pengeluaran" (myBCA) dikenali arahnya.

## 1.1.1 (2026-12-05)

- Memperbaiki "Transfer Masuk" SeaBank yang tidak menjadi draf.
- Transfer "kepada" seseorang dikenali sebagai pengeluaran.
- Pengaturan menampilkan notifikasi terakhir yang terbaca beserta hasilnya (disimpan di HP saja, dihapus saat pembaca dimatikan).

## 1.1.0 (2026-12-05)

- Catat dan Ubah tampil sebagai pop up dengan pilihan kategori berbentuk dropdown, lalu Simpan.
- Geser transaksi ke kiri untuk Ubah atau Hapus; ikon dan nominal tetap terlihat.
- Memperbaiki halaman yang meregang saat digulir melewati ujung.
- Tampilan disamakan dengan desain: huruf Plus Jakarta Sans, kartu utama, tombol timbul, navigasi membulat, dan animasi (mati bila HP mengurangi gerakan).
- Fitur dompet dihapus: tidak ada lagi saldo, transfer, dan pengelolaan dompet. Beranda menampilkan total pemasukan dan total pengeluaran.
- Transfer yang pernah dicatat tetap tersimpan dan ikut backup, tetapi tidak ditampilkan.
- CSV tidak lagi berisi kolom dompet.
- Notifikasi isi ulang (top up) menunggu kamu memilih jenisnya.

## 1.0.0 (2026-12-05)

Rilis pertama.

- Catat pengeluaran, pemasukan, dan transfer antar dompet.
- Dompet, kategori, riwayat per bulan, dan ringkasan dengan diagram.
- Draf transaksi dari notifikasi bank atau e-wallet (opsional).
- Backup dan pulihkan (JSON), ekspor CSV.
- Kunci aplikasi dengan sidik jari atau PIN (opsional).
- Tanpa izin internet.
