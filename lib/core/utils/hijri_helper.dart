/// Utiliti Kalendar Hijri, sokongan tarikh Hijri rasmi JAKIM,
/// penandaan hari-hari penting Islam di Malaysia, serta pengiraan hari puasa.
class HijriDate {
  final int year;
  final int month; // 1..12
  final int day; // 1..30
  final bool isOfficialJakim;

  const HijriDate({
    required this.year,
    required this.month,
    required this.day,
    this.isOfficialJakim = false,
  });

  String get monthName => HijriHelper.monthName(month);

  String get formatted => '$day $monthName ${year}H';

  String get shortFormatted => '$day ${HijriHelper.shortMonthName(month)}';

  String get isoKey =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  @override
  String toString() => formatted;
}

class IslamicEvent {
  final int hijriMonth;
  final int hijriDay;
  final String title;
  final String description;
  final bool isFastingRelated;

  const IslamicEvent({
    required this.hijriMonth,
    required this.hijriDay,
    required this.title,
    required this.description,
    this.isFastingRelated = false,
  });
}

enum FastingDayCategory {
  wajibRamadhan,
  haramBerpuasa,
  sunatKhas,
  ayyamulBidh,
  sunatIsninKhamis,
  biasa,
}

class FastingDayClassification {
  final FastingDayCategory category;
  final String label;
  final String detail;
  final bool isRecommended;
  final bool isForbidden;

  const FastingDayClassification({
    required this.category,
    required this.label,
    required this.detail,
    this.isRecommended = false,
    this.isForbidden = false,
  });
}

class HijriHelper {
  HijriHelper._();

  static const List<String> _monthNames = [
    '',
    'Muharram',
    'Safar',
    'Rabiulawal',
    'Rabiulakhir',
    'Jamadilawal',
    'Jamadilakhir',
    'Rejab',
    'Syaaban',
    'Ramadhan',
    'Syawal',
    'Zulkaedah',
    'Zulhijjah',
  ];

  static const List<String> _shortMonthNames = [
    '',
    'Muh',
    'Saf',
    'R.Awl',
    'R.Akh',
    'J.Awl',
    'J.Akh',
    'Rej',
    'Sya',
    'Ram',
    'Syw',
    'Zkd',
    'Zhj',
  ];

  static String monthName(int month) {
    if (month < 1 || month > 12) return '';
    return _monthNames[month];
  }

  static String shortMonthName(int month) {
    if (month < 1 || month > 12) return '';
    return _shortMonthNames[month];
  }

  /// Parse rentetan tarikh Hijri rasmi daripada JAKIM (format '1448-07-22').
  static HijriDate? parseJakimHijri(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 30) return null;
    return HijriDate(
      year: year,
      month: month,
      day: day,
      isOfficialJakim: true,
    );
  }

  /// Penukaran sandaran Masihi -> Hijri (algoritma jadual Kuwaiti / Islamik)
  /// digunakan hanya apabila tarikh tersebut belum ada dalam cache rasmi JAKIM.
  static HijriDate fromGregorianFallback(DateTime date, {int dayAdjustment = 0}) {
    final adjusted = date.add(Duration(days: dayAdjustment));
    final y = adjusted.year;
    final m = adjusted.month;
    final d = adjusted.day;

    int jd;
    if (y > 1582 || (y == 1582 && m > 10) || (y == 1582 && m == 10 && d > 14)) {
      jd = ((1461 * (y + 4800 + ((m - 14) ~/ 12))) ~/ 4) +
          ((367 * (m - 2 - 12 * ((m - 14) ~/ 12))) ~/ 12) -
          ((3 * ((y + 4900 + ((m - 14) ~/ 12)) ~/ 100)) ~/ 4) +
          d -
          32075;
    } else {
      jd = 367 * y -
          ((7 * (y + 5001 + ((m - 9) ~/ 7))) ~/ 4) +
          ((275 * m) ~/ 9) +
          d +
          1729777;
    }

    int l = jd - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;
    final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
        (l ~/ 5670) * ((43 * l) ~/ 15238);
    l = l -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final hijriMonth = (24 * l) ~/ 709;
    final hijriDay = l - ((709 * hijriMonth) ~/ 24);
    final hijriYear = 30 * n + j - 30;

    return HijriDate(
      year: hijriYear,
      month: hijriMonth.clamp(1, 12),
      day: hijriDay.clamp(1, 30),
      isOfficialJakim: false,
    );
  }

  /// Senarai tarikh penting Islam & puasa mengikut takwim Malaysia.
  static const List<IslamicEvent> importantEvents = [
    IslamicEvent(
      hijriMonth: 1,
      hijriDay: 1,
      title: 'Awal Muharram (Maal Hijrah)',
      description: 'Permulaan Tahun Baru Islam.',
    ),
    IslamicEvent(
      hijriMonth: 1,
      hijriDay: 9,
      title: 'Hari Tasu\'a',
      description: 'Disunatkan berpuasa sunat Hari Tasu\'a.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 1,
      hijriDay: 10,
      title: 'Hari Asyura',
      description: 'Puasa sunat Asyura menghapuskan dosa setahun yang lalu.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 3,
      hijriDay: 12,
      title: 'Maulidur Rasul SAW',
      description: 'Memperingati kelahiran junjungan mulia Nabi Muhammad SAW.',
    ),
    IslamicEvent(
      hijriMonth: 7,
      hijriDay: 27,
      title: 'Israk & Mikraj',
      description: 'Peristiwa agung perjalanan Nabi SAW & pensyariatan solat 5 waktu.',
    ),
    IslamicEvent(
      hijriMonth: 8,
      hijriDay: 15,
      title: 'Nisfu Syaaban',
      description: 'Pertengahan bulan Syaaban, digalakkan memperbanyakkan doa & puasa sunat.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 9,
      hijriDay: 1,
      title: 'Awal Ramadhan',
      description: 'Bermulanya ibadah puasa wajib bulan Ramadhan.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 9,
      hijriDay: 17,
      title: 'Nuzul Al-Quran',
      description: 'Memperingati peristiwa penurunan wahyu pertama Al-Quran.',
    ),
    IslamicEvent(
      hijriMonth: 10,
      hijriDay: 1,
      title: 'Hari Raya Aidilfitri',
      description: 'Hari kemenangan umat Islam — haram berpuasa pada hari ini.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 12,
      hijriDay: 9,
      title: 'Hari Arafah',
      description: 'Disunatkan berpuasa bagi yang tidak menunaikan haji (hapus dosa 2 tahun).',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 12,
      hijriDay: 10,
      title: 'Hari Raya Aidiladha',
      description: 'Hari Raya Korban — haram berpuasa pada hari ini.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 12,
      hijriDay: 11,
      title: 'Hari Tasyrik (1)',
      description: 'Hari makan dan minum — haram berpuasa.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 12,
      hijriDay: 12,
      title: 'Hari Tasyrik (2)',
      description: 'Hari makan dan minum — haram berpuasa.',
      isFastingRelated: true,
    ),
    IslamicEvent(
      hijriMonth: 12,
      hijriDay: 13,
      title: 'Hari Tasyrik (3)',
      description: 'Hari makan dan minum — haram berpuasa.',
      isFastingRelated: true,
    ),
  ];

  static IslamicEvent? eventFor(HijriDate hijri) {
    for (final e in importantEvents) {
      if (e.hijriMonth == hijri.month && e.hijriDay == hijri.day) {
        return e;
      }
    }
    return null;
  }

  /// Mengklasifikasikan status puasa bagi sesuatu tarikh Hijri & hari Masihi.
  static FastingDayClassification classifyFastingDay(
    HijriDate hijri,
    DateTime gregorian,
  ) {
    // 1. Hari Haram Berpuasa
    if (hijri.month == 10 && hijri.day == 1) {
      return const FastingDayClassification(
        category: FastingDayCategory.haramBerpuasa,
        label: 'Haram Berpuasa (Aidilfitri)',
        detail: '1 Syawal — Dilarang berpuasa pada Hari Raya Aidilfitri.',
        isForbidden: true,
      );
    }
    if (hijri.month == 12 && (hijri.day >= 10 && hijri.day <= 13)) {
      final isEid = hijri.day == 10;
      return FastingDayClassification(
        category: FastingDayCategory.haramBerpuasa,
        label: isEid
            ? 'Haram Berpuasa (Aidiladha)'
            : 'Haram Berpuasa (Hari Tasyrik)',
        detail: isEid
            ? '10 Zulhijjah — Dilarang berpuasa pada Hari Raya Aidiladha.'
            : '${hijri.day} Zulhijjah — Hari Tasyrik dilarang berpuasa.',
        isForbidden: true,
      );
    }

    // 2. Puasa Wajib Ramadhan
    if (hijri.month == 9) {
      return FastingDayClassification(
        category: FastingDayCategory.wajibRamadhan,
        label: 'Puasa Wajib Ramadhan (Hari ke-${hijri.day})',
        detail: 'Bulan Ramadhan al-Mubarak. Pastikan berniat puasa sebelum Subuh.',
        isRecommended: true,
      );
    }

    // 3. Puasa Sunat Khas
    if (hijri.month == 12 && hijri.day == 9) {
      return const FastingDayClassification(
        category: FastingDayCategory.sunatKhas,
        label: 'Puasa Sunat Hari Arafah',
        detail: '9 Zulhijjah — Sangat digalakkan bagi yang tidak mengerjakan haji.',
        isRecommended: true,
      );
    }
    if (hijri.month == 1 && (hijri.day == 9 || hijri.day == 10)) {
      return FastingDayClassification(
        category: FastingDayCategory.sunatKhas,
        label: hijri.day == 9
            ? 'Puasa Sunat Hari Tasu\'a'
            : 'Puasa Sunat Hari Asyura',
        detail: '${hijri.day} Muharram — Puasa sunat utama bulan Muharram.',
        isRecommended: true,
      );
    }
    if (hijri.month == 10 && hijri.day >= 2 && hijri.day <= 7) {
      return FastingDayClassification(
        category: FastingDayCategory.sunatKhas,
        label: 'Puasa Sunat Enam Syawal',
        detail: 'Digalakkan berpuasa 6 hari pada bulan Syawal.',
        isRecommended: true,
      );
    }

    // 4. Ayyamul Bidh (13, 14, 15 Hijri)
    if (hijri.day == 13 || hijri.day == 14 || hijri.day == 15) {
      return FastingDayClassification(
        category: FastingDayCategory.ayyamulBidh,
        label: 'Puasa Sunat Ayyamul Bidh (${hijri.day} ${hijri.monthName})',
        detail: 'Puasa Hari Putih (13, 14 & 15 setiap bulan Hijri).',
        isRecommended: true,
      );
    }

    // 5. Puasa Sunat Isnin & Khamis
    if (gregorian.weekday == DateTime.monday ||
        gregorian.weekday == DateTime.thursday) {
      final dayLabel =
          gregorian.weekday == DateTime.monday ? 'Isnin' : 'Khamis';
      return FastingDayClassification(
        category: FastingDayCategory.sunatIsninKhamis,
        label: 'Puasa Sunat Hari $dayLabel',
        detail: 'Hari $dayLabel — Amalan sunnah Nabi SAW diangkat amalan mingguan.',
        isRecommended: true,
      );
    }

    return const FastingDayClassification(
      category: FastingDayCategory.biasa,
      label: 'Hari Biasa',
      detail: 'Rujuk waktu Imsak, Subuh & Maghrib jika berpuasa ganti/sunat.',
    );
  }
}
