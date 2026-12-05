# Berkontribusi

Terima kasih sudah mau membantu. Bahasa Indonesia atau Inggris sama-sama diterima.

## Sebelum mengubah kode

Buka issue dulu untuk fitur baru atau perubahan besar, supaya arahnya disepakati.

## Aturan proyek

- Aplikasi tetap offline: jangan menambah izin internet, analitik, atau iklan.
- Nominal disimpan sebagai bilangan bulat Rupiah, tidak pernah `double`.
- Perubahan skema database wajib disertai migrasi dan tesnya.
- Tambah paket hanya jika Flutter atau Android tidak bisa melakukannya dengan wajar.
- Teks yang dilihat pengguna ditulis dalam bahasa Indonesia.

## Pull request

Buat cabang dari `master`, lalu pastikan keduanya lolos:

```bash
flutter analyze && flutter test
```

Logika baru disertai tes. Dengan mengirim kontribusi, kamu setuju karyamu dirilis di bawah [lisensi MIT](LICENSE).

## Jangan sertakan data asli

Contoh notifikasi, tangkapan layar, dan berkas backup harus disamarkan: nama, nomor rekening, nomor telepon, nominal asli, dan kode OTP. Jangan pernah meng-commit `key.properties` atau berkas `.jks`.
