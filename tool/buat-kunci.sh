#!/bin/bash
# Creates the release signing key outside the project and android/key.properties.
# The password is typed by you and is never printed.
set -euo pipefail
cd "$(dirname "$0")/.."

store="$HOME/moneytracker.jks"
props="android/key.properties"
if [ -e "$store" ] || [ -e "$props" ]; then
  echo "Sudah ada $store atau $props. Tidak ada yang diubah."
  exit 1
fi

keytool="keytool"
studio="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
if [ -x "$studio" ]; then keytool="$studio"; fi

echo "Buat kata sandi kunci (minimal 6 karakter, tidak tampil saat diketik)."
IFS= read -rsp "Kata sandi: " KSPASS; echo
IFS= read -rsp "Ulangi    : " again; echo
if [ "$KSPASS" != "$again" ]; then echo "Tidak sama. Coba lagi."; exit 1; fi
if [ "${#KSPASS}" -lt 6 ]; then echo "Terlalu pendek. Coba lagi."; exit 1; fi
export KSPASS

"$keytool" -genkeypair -keystore "$store" -alias moneytracker \
  -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=MarchAja" \
  -storepass:env KSPASS -keypass:env KSPASS
chmod 600 "$store"

umask 077
{
  echo "storeFile=$store"
  printf 'storePassword=%s\n' "${KSPASS//\\/\\\\}"
  echo "keyAlias=moneytracker"
  printf 'keyPassword=%s\n' "${KSPASS//\\/\\\\}"
} > "$props"

echo
echo "SELESAI. Kunci: $store"
echo "Simpan cadangan berkas itu dan kata sandinya di tempat aman."
