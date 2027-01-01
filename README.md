# MySolat — Aplikasi Waktu Solat Rasmi JAKIM Malaysia

Aplikasi mudah alih Flutter (Android & iOS) gaya Muslim Pro yang direka khusus untuk ketepatan **Waktu Solat Rasmi JAKIM**, **Auto-GPS Zon Malaysia**, **Waktu Penting Berpuasa**, **Notifikasi Azan**, **Kompas Kiblat**, **Doa Harian**, dan **Kalendar Hijri**.

## Ciri-Ciri Utama

1. **Waktu Solat Rasmi JAKIM (Sync Harian + Offline SQLite)**
   - Menarik data jadual rasmi terus daripada **Portal e-Solat JAKIM** (`e-solat.gov.my/index.php?r=esolatApi/takwimsolat`) dengan sandaran automatik ke `api.waktusolat.app` (sumber data JAKIM).
   - Penyegerakan harian automatik (pada permulaan app, apabila kembali dari latar belakang, dan secara automatik selepas tengah malam Waktu Piawai Malaysia `UTC+8`).
   - Cache SQLite tempatan (`sqflite`) memastikan waktu solat kekal tepat walaupun tanpa internet, termasuk pra-muat bulan hadapan menjelang hujung bulan.
2. **Auto-GPS → Zon Rasmi JAKIM (69 Zon Malaysia)**
   - Memetakan koordinat GPS semasa terus kepada kod zon rasmi JAKIM (cth. `WLY01`, `SGR01`, `JHR02`) melalui semakan sempadan poligon serta sandaran padanan daerah offline.
   - Apabila pengguna berpindah kawasan/negeri, zon dikemas kini dan semua notifikasi Azan dijadualkan semula secara automatik.
   - Carian manual kesemua 69 zon JAKIM tersedia pada bila-bila masa.
3. **Waktu Penting Berpuasa**
   - Paparan khas **Sahur** (peringatan boleh laras 15–60 minit sebelum Imsak), **Imsak** (JAKIM), **Subuh** (mula puasa), dan **Maghrib / Berbuka Puasa** (JAKIM).
   - Kiraan detik undur (*live countdown*) ke Imsak/Berbuka, bar kemajuan puasa harian, dan jumlah tempoh berpuasa hari ini.
   - Pengesanan automatik hari puasa berdasarkan tarikh Hijri JAKIM: **Puasa Wajib Ramadhan**, **Puasa Sunat Isnin & Khamis**, **Ayyamul Bidh (13–15 Hijri)**, **Hari Arafah**, **Asyura & Tasu'a**, **Enam Syawal**, serta amaran jelas **Hari Haram Berpuasa** (Aidilfitri, Aidiladha & Hari Tasyrik).
4. **Notifikasi Azan Tersuai & Peringatan Puasa**
   - Dibundel dengan fail audio rasmi **Azan Makkah**, **Azan Madinah**, **Azan Subuh Khas** (*As-salatu khairum minan-naum*), dan **Nada Ringkas (Takbir)** dalam `android/app/src/main/res/raw/*.mp3` serta bundle iOS `ios/Runner/*.caf` (beserta pratonton audio terus dalam aplikasi).
   - Penjadualan *exact local notifications* berpandukan zon masa `Asia/Kuala_Lumpur` sehingga 7 hari ke hadapan dengan saluran notifikasi Android 8+ khusus bagi setiap suara Azan.
   - Kawalan individu bagi setiap slot (Sahur, Imsak, Subuh, Syuruk, Zohor, Asar, Maghrib, Isyak): **Azan Penuh**, **Nada Ringkas**, atau **Senyap**.
5. **Kompas Kiblat**
   - Kiraan *Great-Circle* tepat ke Kaabah (`21.4225° N, 39.8262° E`), dial kompas interaktif dengan maklum balas haptik apabila tepat menghadap Kiblat (±3°), jarak ke Makkah, dan semakan silang **Bearing Rasmi Zon JAKIM**.
6. **Doa Harian & Doa Puasa**
   - Teks Arab (`Amiri`), transliterasi Rumi, terjemahan Bahasa Melayu, rujukan sumber, carian, kategori (**Puasa & Ramadhan**, **Solat & Azan**, **Doa Harian**, **Pagi & Petang**), pelaras saiz fon Arab, dan kegemaran.
7. **Kalendar Hijri & Takwim Islam**
   - Grid bulanan Masihi + Hijri rasmi JAKIM dengan penandaan hari puasa wajib/sunat/haram dan senarai tarikh penting Islam Malaysia. Ketik mana-mana tarikh untuk lihat jadual waktu solat JAKIM tarikh tersebut.
8. **Widget Skrin Utama Pelbagai Saiz (Material You Automatik)**
   - 3 pilihan saiz boleh laras (**Kompak 4×2**, **Sederhana 4×3**, **Penuh + Puasa 4×4**) yang memaparkan **kesemua 8 waktu JAKIM termasuk Imsak & Dhuha**.
   - Menyorot **waktu solat semasa** secara masa nyata (dikemas kini automatik tepat pada pertukaran waktu) dan **mengikut warna UI telefon pengguna secara automatik** (Material You Dynamic Color pada Android 12+ serta Mod Gelap/Cerah automatik).

## Cara Menjalankan Aplikasi

```bash
cd /home/antigravity/noor_solat
flutter pub get
flutter analyze
flutter test
flutter run
```

Untuk membina APK Android:
```bash
flutter build apk --release
```

---

**Copyright © 2027 by `@mujahidubaidillah`** — Hak Cipta Terpelihara.

