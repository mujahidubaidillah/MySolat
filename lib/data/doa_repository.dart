import '../models/doa_item.dart';

/// Koleksi Doa Harian & Doa Khusus Ibadah Puasa dalam Bahasa Melayu,
/// lengkap dengan teks Arab, transliterasi Rumi, terjemahan dan rujukan.
class DoaRepository {
  DoaRepository._();

  static const List<DoaItem> allDuas = [
    // ================= PUASA & RAMADHAN =================
    DoaItem(
      id: 'niat_puasa_ramadhan',
      title: 'Niat Puasa Ramadhan (Harian)',
      category: DoaCategory.puasa,
      arabic:
          'نَوَيْتُ صَوْمَ غَدٍ عَنْ أَدَاءِ فَرْضِ شَهْرِ رَمَضَانَ هٰذِهِ السَّنَةِ لِلّٰهِ تَعَالَى',
      rumi:
          'Nawaitu sauma ghadin \'an ada\'i fardhi syahri Ramadhana hazihis-sanati lillahi Ta\'ala.',
      translation:
          'Sahaja aku berpuasa esok hari bagi menunaikan fardhu bulan Ramadhan tahun ini kerana Allah Ta\'ala.',
      reference: 'Fiqh Mazhab Syafi\'i (Panduan JAKIM)',
    ),
    DoaItem(
      id: 'niat_puasa_sunat_isnin_khamis',
      title: 'Niat Puasa Sunat Isnin / Khamis',
      category: DoaCategory.puasa,
      arabic: 'نَوَيْتُ صَوْمَ غَدٍ سُنَّةً لِلّٰهِ تَعَالَى',
      rumi: 'Nawaitu sauma ghadin sunnatan lillahi Ta\'ala.',
      translation:
          'Sahaja aku berpuasa sunat esok hari kerana Allah Ta\'ala.',
      reference: 'Panduan Ibadah Puasa Sunat JAKIM',
    ),
    DoaItem(
      id: 'doa_berbuka_sahih',
      title: 'Doa Berbuka Puasa (Riwayat Sahih)',
      category: DoaCategory.puasa,
      arabic:
          'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللّٰهُ',
      rumi:
          'Dzahabaz-zhama\'u wabtallatil-\'uruqu, wa tsabatal-ajru in syaa Allah.',
      translation:
          'Telah hilang rasa dahaga, telah basah urat-urat, dan telah tetap pahala insya-Allah.',
      reference: 'HR. Abu Daud (2357) — Hasan',
    ),
    DoaItem(
      id: 'doa_berbuka_masyhur',
      title: 'Doa Berbuka Puasa (Masyhur)',
      category: DoaCategory.puasa,
      arabic:
          'اَللّٰهُمَّ لَكَ صُمْتُ وَبِكَ آمَنْتُ وَعَلَى رِزْقِكَ أَفْطَرْتُ بِرَحْمَتِكَ يَا أَرْحَمَ الرَّاحِمِينَ',
      rumi:
          'Allahumma laka shumtu wa bika amantu wa \'ala rizqika afthartu birahmatika ya arhamar-rahimin.',
      translation:
          'Ya Allah, kerana-Mu aku berpuasa, kepada-Mu aku beriman, dan dengan rezeki-Mu aku berbuka dengan rahmat-Mu wahai Tuhan Yang Maha Pengasih.',
      reference: 'Amalan masyhur (HR. Abu Daud 2358)',
    ),
    DoaItem(
      id: 'doa_lailatul_qadar',
      title: 'Doa Malam Lailatul Qadar',
      category: DoaCategory.puasa,
      arabic: 'اَللّٰهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
      rumi: 'Allahumma innaka \'afuwwun tuhibbul-\'afwa fa\'fu \'anni.',
      translation:
          'Ya Allah, sesungguhnya Engkau Maha Pengampun dan suka mengampuni, maka ampunilah aku.',
      reference: 'HR. Tirmizi (3513) — Sahih',
    ),

    // ================= SOLAT & AZAN =================
    DoaItem(
      id: 'doa_selepas_azan',
      title: 'Doa Selepas Azan',
      category: DoaCategory.solat,
      arabic:
          'اَللّٰهُمَّ رَبَّ هٰذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ',
      rumi:
          'Allahumma rabba hazihid-da\'watit-tammah, was-salatil-qa\'imah, ati Muhammadanil-wasilata wal-fadhilah, wab\'athhu maqaman mahmudanil-lazi wa\'adtah.',
      translation:
          'Ya Allah, Tuhan yang memiliki seruan yang sempurna ini dan solat yang akan didirikan, kurniakanlah kepada Nabi Muhammad al-wasilah dan kelebihan, serta bangkitkanlah baginda di tempat yang terpuji seperti yang Engkau janjikan.',
      reference: 'HR. Bukhari (614)',
    ),
    DoaItem(
      id: 'doa_dhuha',
      title: 'Doa Solat Sunat Dhuha',
      category: DoaCategory.solat,
      arabic:
          'اَللّٰهُمَّ إِنَّ الضُّحَاءَ ضُحَاؤُكَ، وَالْبَهَاءَ بَهَاؤُكَ، وَالْجَمَالَ جَمَالُكَ، وَالْقُوَّةَ قُوَّتُكَ، وَالْقُدْرَةَ قُدْرَتُكَ، وَالْعِصْمَةَ عِصْمَتُكَ',
      rumi:
          'Allahumma innad-dhuha\'a dhuha\'uka, wal-baha\'a baha\'uka, wal-jamala jamaluka, wal-quwwata quwwatuka, wal-qudrata qudratuka, wal-\'ismata \'ismatuka.',
      translation:
          'Ya Allah, sesungguhnya waktu Dhuha itu waktu Dhuha-Mu, kecantikan itu kecantikan-Mu, keindahan itu keindahan-Mu, kekuatan itu kekuatan-Mu, kekuasaan itu kekuasaan-Mu dan perlindungan itu perlindungan-Mu.',
      reference: 'Doa Dhuha Masyhur (Panduan JAKIM)',
    ),
    DoaItem(
      id: 'doa_masuk_masjid',
      title: 'Doa Masuk Masjid',
      category: DoaCategory.solat,
      arabic: 'اَللّٰهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
      rumi: 'Allahummaf-tah li abwaba rahmatik.',
      translation: 'Ya Allah, bukakanlah bagiku pintu-pintu rahmat-Mu.',
      reference: 'HR. Muslim (713)',
    ),
    DoaItem(
      id: 'doa_keluar_masjid',
      title: 'Doa Keluar Masjid',
      category: DoaCategory.solat,
      arabic: 'اَللّٰهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
      rumi: 'Allahumma inni as\'aluka min fadhlik.',
      translation:
          'Ya Allah, sesungguhnya aku memohon kepada-Mu daripada kurniaan-Mu.',
      reference: 'HR. Muslim (713)',
    ),

    // ================= DOA HARIAN =================
    DoaItem(
      id: 'doa_sebelum_makan',
      title: 'Doa Sebelum Makan / Bersahur',
      category: DoaCategory.harian,
      arabic:
          'بِسْمِ اللّٰهِ، اَللّٰهُمَّ بَارِكْ لَنَا فِيمَا رَزَقْتَنَا وَقِنَا عَذَابَ النَّارِ',
      rumi:
          'Bismillah, Allahumma barik lana fima razaqtana wa qina \'azaban-nar.',
      translation:
          'Dengan nama Allah. Ya Allah, berkatilah rezeki yang Engkau kurniakan kepada kami dan peliharalah kami daripada azab neraka.',
      reference: 'HR. Ibn al-Sunni',
    ),
    DoaItem(
      id: 'doa_selepas_makan',
      title: 'Doa Selepas Makan',
      category: DoaCategory.harian,
      arabic:
          'الْحَمْدُ لِلّٰهِ الَّذِي أَطْعَمَنَا وَسَقَانَا وَجَعَلَنَا مِنَ الْمُسْلِمِينَ',
      rumi:
          'Alhamdulillahil-lazi ath\'amana wa saqana wa ja\'alana minal-muslimin.',
      translation:
          'Segala puji bagi Allah yang telah memberi kami makan dan minum serta menjadikan kami daripada golongan orang Islam.',
      reference: 'HR. Abu Daud (3850) & Tirmizi',
    ),
    DoaItem(
      id: 'doa_keluar_rumah',
      title: 'Doa Keluar Rumah',
      category: DoaCategory.harian,
      arabic:
          'بِسْمِ اللّٰهِ تَوَكَّلْتُ عَلَى اللّٰهِ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللّٰهِ',
      rumi:
          'Bismillahi tawakkaltu \'alallah, wa la haula wa la quwwata illa billah.',
      translation:
          'Dengan nama Allah, aku bertawakkal kepada Allah; tiada daya dan tiada kekuatan melainkan dengan pertolongan Allah.',
      reference: 'HR. Abu Daud (5095) & Tirmizi',
    ),
    DoaItem(
      id: 'doa_naik_kenderaan',
      title: 'Doa Menaiki Kenderaan',
      category: DoaCategory.harian,
      arabic:
          'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هٰذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ، وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ',
      rumi:
          'Subhanal-lazi sakhkhara lana haza wa ma kunna lahu muqrinin, wa inna ila rabbina lamunqalibun.',
      translation:
          'Maha Suci Tuhan yang telah menundukkan kenderaan ini untuk kami, sedangkan kami sebelumnya tidak mampu menguasainya. Sesungguhnya kepada Tuhan kamilah kami akan kembali.',
      reference: 'Surah Az-Zukhruf: 13–14',
    ),
    DoaItem(
      id: 'doa_sebelum_tidur',
      title: 'Doa Sebelum Tidur',
      category: DoaCategory.harian,
      arabic: 'بِاسْمِكَ اللّٰهُمَّ أَمُوتُ وَأَحْيَا',
      rumi: 'Bismikallahumma amutu wa ahya.',
      translation: 'Dengan nama-Mu ya Allah, aku mati dan aku hidup.',
      reference: 'HR. Bukhari (6324)',
    ),
    DoaItem(
      id: 'doa_bangun_tidur',
      title: 'Doa Bangun Tidur',
      category: DoaCategory.harian,
      arabic:
          'الْحَمْدُ لِلّٰهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
      rumi:
          'Alhamdulillahil-lazi ahyana ba\'da ma amatana wa ilaihin-nusyur.',
      translation:
          'Segala puji bagi Allah yang menghidupkan kami setelah mematikan kami, dan kepada-Nya kami dikembalikan.',
      reference: 'HR. Bukhari (6312)',
    ),

    // ================= PAGI & PETANG =================
    DoaItem(
      id: 'sayyidul_istighfar',
      title: 'Sayyidul Istighfar (Penghulu Istighfar)',
      category: DoaCategory.pagiPetang,
      arabic:
          'اَللّٰهُمَّ أَنْتَ رَبِّي لَا إِلٰهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
      rumi:
          'Allahumma anta rabbi la ilaha illa anta, khalaqtani wa ana \'abduka, wa ana \'ala \'ahdika wa wa\'dika mastatha\'tu, a\'uzu bika min syarri ma shana\'tu, abu\'u laka bini\'matika \'alayya, wa abu\'u bizanbi faghfir li fa innahu la yaghfiruz-zunuba illa anta.',
      translation:
          'Ya Allah, Engkaulah Tuhanku, tiada Tuhan selain Engkau. Engkau menciptakanku dan aku hamba-Mu. Aku setia pada perjanjian dan janji-Mu sedaya upayaku. Aku berlindung dengan-Mu daripada keburukan perbuatanku. Aku mengakui nikmat-Mu atasku dan aku mengakui dosaku, maka ampunilah aku kerana sesungguhnya tiada yang mengampuni dosa melainkan Engkau.',
      reference: 'HR. Bukhari (6306)',
    ),
    DoaItem(
      id: 'doa_kebaikan_dunia_akhirat',
      title: 'Doa Kebaikan Dunia & Akhirat',
      category: DoaCategory.pagiPetang,
      arabic:
          'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
      rumi:
          'Rabbana atina fid-dunya hasanatan wa fil-akhirati hasanatan wa qina \'azaban-nar.',
      translation:
          'Wahai Tuhan kami, berilah kami kebaikan di dunia dan kebaikan di akhirat, serta peliharalah kami daripada azab neraka.',
      reference: 'Surah Al-Baqarah: 201',
    ),
    DoaItem(
      id: 'zikir_perlindungan',
      title: 'Zikir Perlindungan Pagi & Petang (3x)',
      category: DoaCategory.pagiPetang,
      arabic:
          'بِسْمِ اللّٰهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
      rumi:
          'Bismillahil-lazi la yadhurru ma\'asmihi syai\'un fil-ardhi wa la fis-sama\'i wa huwas-sami\'ul-\'alim.',
      translation:
          'Dengan nama Allah yang tidak memudaratkan bersama nama-Nya sesuatu pun di bumi mahupun di langit, dan Dialah Yang Maha Mendengar lagi Maha Mengetahui.',
      reference: 'HR. Abu Daud (5088) & Tirmizi',
    ),
    DoaItem(
      id: 'doa_ilmu_rezeki_amal',
      title: 'Doa Ilmu Bermanfaat & Rezeki Halal',
      category: DoaCategory.pagiPetang,
      arabic:
          'اَللّٰهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا',
      rumi:
          'Allahumma inni as\'aluka \'ilman nafi\'an, wa rizqan thayyiban, wa \'amalan mutaqabbalan.',
      translation:
          'Ya Allah, sesungguhnya aku memohon kepada-Mu ilmu yang bermanfaat, rezeki yang baik (halal), dan amalan yang diterima.',
      reference: 'HR. Ibn Majah (925) — Sahih',
    ),
    DoaItem(
      id: 'doa_ketetapan_hati',
      title: 'Doa Ketetapan Hati di Atas Agama',
      category: DoaCategory.harian,
      arabic:
          'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ',
      rumi: 'Ya muqallibal-qulub, tsabbit qalbi \'ala dinik.',
      translation:
          'Wahai Tuhan yang membolak-balikkan hati, tetapkanlah hatiku di atas agama-Mu.',
      reference: 'HR. Tirmizi (2140) — Sahih',
    ),
    DoaItem(
      id: 'doa_kedua_ibu_bapa',
      title: 'Doa Untuk Kedua Ibu Bapa',
      category: DoaCategory.harian,
      arabic:
          'رَبِّ اغْفِرْ لِي وَلِوَالِدَيَّ وَارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا',
      rumi:
          'Rabbighfir li waliwalidayya warhamhuma kama rabbayani shaghira.',
      translation:
          'Wahai Tuhanku, ampunilah dosaku dan dosa kedua ibu bapaku, serta kasihanilah mereka sebagaimana mereka mendidikku sejak kecil.',
      reference: 'Surah Al-Isra\': 24',
    ),
    DoaItem(
      id: 'doa_dipermudah_urusan',
      title: 'Doa Dipermudahkan Segala Urusan',
      category: DoaCategory.harian,
      arabic:
          'رَبِّ اشْرَحْ لِي صَدْرِي، وَيَسِّرْ لِي أَمْرِي، وَاحْلُلْ عُقْدَةً مِنْ لِسَانِي، يَفْقَهُوا قَوْلِي',
      rumi:
          'Rabbisy-rah li shadri, wa yassir li amri, wahlul \'uqdatan min lisani, yafqahu qauli.',
      translation:
          'Wahai Tuhanku, lapangkanlah dadaku, mudahkanlah urusanku, dan lepaskanlah kekakuan daripada lidahku agar mereka memahami perkataanku.',
      reference: 'Surah Taha: 25–28',
    ),
  ];

  /// Memilih satu "Doa Hari Ini" (Doa of the Day) secara automatik dan konsisten
  /// sepanjang hari berdasarkan tarikh tempatan Malaysia, dan bertukar setiap hari!
  static DoaItem doaOfTheDay(DateTime dateMyt) {
    final dayEpoch =
        DateTime.utc(dateMyt.year, dateMyt.month, dateMyt.day)
            .difference(DateTime.utc(2025, 1, 1))
            .inDays;
    final idx = ((dayEpoch % allDuas.length) + allDuas.length) % allDuas.length;
    return allDuas[idx];
  }
}
