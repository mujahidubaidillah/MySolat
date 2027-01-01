import '../core/utils/malaysia_time.dart';

enum PrayerKey {
  imsak,
  fajr,
  syuruk,
  dhuha,
  dhuhr,
  asr,
  maghrib,
  isha,
}

extension PrayerKeyMeta on PrayerKey {
  String get malayName {
    switch (this) {
      case PrayerKey.imsak:
        return 'Imsak';
      case PrayerKey.fajr:
        return 'Subuh';
      case PrayerKey.syuruk:
        return 'Syuruk';
      case PrayerKey.dhuha:
        return 'Dhuha';
      case PrayerKey.dhuhr:
        return 'Zohor';
      case PrayerKey.asr:
        return 'Asar';
      case PrayerKey.maghrib:
        return 'Maghrib';
      case PrayerKey.isha:
        return 'Isyak';
    }
  }

  String get arabicName {
    switch (this) {
      case PrayerKey.imsak:
        return 'الإمساك';
      case PrayerKey.fajr:
        return 'الفجر';
      case PrayerKey.syuruk:
        return 'الشروق';
      case PrayerKey.dhuha:
        return 'الضحى';
      case PrayerKey.dhuhr:
        return 'الظهر';
      case PrayerKey.asr:
        return 'العصر';
      case PrayerKey.maghrib:
        return 'المغرب';
      case PrayerKey.isha:
        return 'العشاء';
    }
  }

  String get shortSubtitle {
    switch (this) {
      case PrayerKey.imsak:
        return 'Berjaga-jaga sebelum Subuh (Puasa)';
      case PrayerKey.fajr:
        return 'Solat Fardhu • Mula Puasa';
      case PrayerKey.syuruk:
        return 'Terbit Matahari';
      case PrayerKey.dhuha:
        return 'Mula Waktu Solat Sunat Dhuha';
      case PrayerKey.dhuhr:
        return 'Solat Fardhu Tengah Hari';
      case PrayerKey.asr:
        return 'Solat Fardhu Petang';
      case PrayerKey.maghrib:
        return 'Solat Fardhu • Waktu Berbuka Puasa';
      case PrayerKey.isha:
        return 'Solat Fardhu Malam';
    }
  }

  /// Sama ada waktu ini merupakan 5 waktu solat fardhu utama.
  bool get isFardhu {
    return this == PrayerKey.fajr ||
        this == PrayerKey.dhuhr ||
        this == PrayerKey.asr ||
        this == PrayerKey.maghrib ||
        this == PrayerKey.isha;
  }

  /// Sama ada waktu ini penting secara langsung untuk ibadah berpuasa.
  bool get isFastingMilestone {
    return this == PrayerKey.imsak ||
        this == PrayerKey.fajr ||
        this == PrayerKey.maghrib;
  }
}

class PrayerEntry {
  final PrayerKey key;
  final DateTime time;

  const PrayerEntry({required this.key, required this.time});
}

/// Jadual waktu solat harian rasmi daripada JAKIM e-Solat untuk satu zon dan tarikh.
class DailyPrayerTime {
  final String zone;
  final String dateIso; // yyyy-MM-dd
  final String hijri; // yyyy-MM-dd (cth: 1448-07-22)
  final String dayName;
  final DateTime imsak;
  final DateTime fajr;
  final DateTime syuruk;
  final DateTime dhuha;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final String? bearing;
  final String source;
  final DateTime syncedAt;

  const DailyPrayerTime({
    required this.zone,
    required this.dateIso,
    required this.hijri,
    required this.dayName,
    required this.imsak,
    required this.fajr,
    required this.syuruk,
    required this.dhuha,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    this.bearing,
    required this.source,
    required this.syncedAt,
  });

  DateTime get date => DateTime.parse(dateIso);

  List<PrayerEntry> get allEntries => [
        PrayerEntry(key: PrayerKey.imsak, time: imsak),
        PrayerEntry(key: PrayerKey.fajr, time: fajr),
        PrayerEntry(key: PrayerKey.syuruk, time: syuruk),
        PrayerEntry(key: PrayerKey.dhuha, time: dhuha),
        PrayerEntry(key: PrayerKey.dhuhr, time: dhuhr),
        PrayerEntry(key: PrayerKey.asr, time: asr),
        PrayerEntry(key: PrayerKey.maghrib, time: maghrib),
        PrayerEntry(key: PrayerKey.isha, time: isha),
      ];

  List<PrayerEntry> get fardhuEntries =>
      allEntries.where((e) => e.key.isFardhu).toList();

  DateTime timeFor(PrayerKey key) {
    switch (key) {
      case PrayerKey.imsak:
        return imsak;
      case PrayerKey.fajr:
        return fajr;
      case PrayerKey.syuruk:
        return syuruk;
      case PrayerKey.dhuha:
        return dhuha;
      case PrayerKey.dhuhr:
        return dhuhr;
      case PrayerKey.asr:
        return asr;
      case PrayerKey.maghrib:
        return maghrib;
      case PrayerKey.isha:
        return isha;
    }
  }

  /// Mendapatkan waktu solat fardhu / utama seterusnya berbanding [now].
  /// Pulangkan null jika telah melepasi Isyak hari ini (perlu rujuk Subuh esok).
  PrayerEntry? nextPrayer(DateTime now) {
    final milestones = [
      PrayerEntry(key: PrayerKey.fajr, time: fajr),
      PrayerEntry(key: PrayerKey.syuruk, time: syuruk),
      PrayerEntry(key: PrayerKey.dhuhr, time: dhuhr),
      PrayerEntry(key: PrayerKey.asr, time: asr),
      PrayerEntry(key: PrayerKey.maghrib, time: maghrib),
      PrayerEntry(key: PrayerKey.isha, time: isha),
    ];
    for (final entry in milestones) {
      if (entry.time.isAfter(now)) {
        return entry;
      }
    }
    return null;
  }

  /// Mendapatkan waktu solat semasa yang sedang berlangsung pada [now].
  PrayerKey currentPrayerKey(DateTime now) {
    if (now.isBefore(imsak)) return PrayerKey.isha;
    if (now.isBefore(fajr)) return PrayerKey.imsak;
    if (now.isBefore(syuruk)) return PrayerKey.fajr;
    if (now.isBefore(dhuha)) return PrayerKey.syuruk;
    if (now.isBefore(dhuhr)) return PrayerKey.dhuha;
    if (now.isBefore(asr)) return PrayerKey.dhuhr;
    if (now.isBefore(maghrib)) return PrayerKey.asr;
    if (now.isBefore(isha)) return PrayerKey.maghrib;
    return PrayerKey.isha;
  }

  /// Tempoh berpuasa hari ini dari Subuh (Fajr) sehingga Maghrib (Berbuka).
  Duration get fastingDuration => maghrib.difference(fajr);

  /// Parse satu objek dari respons rasmi JAKIM e-Solat (`takwimsolat`).
  factory DailyPrayerTime.fromJakimJson(
    Map<String, dynamic> item, {
    required String zone,
    String? bearing,
    required DateTime syncedAt,
  }) {
    final parsedDate = MalaysiaTime.parseJakimDate(item['date'].toString());
    final dateIso = MalaysiaTime.formatIsoDate(parsedDate);
    final fajr = MalaysiaTime.parseJakimDateTime(parsedDate, item['fajr'].toString());
    final syuruk = MalaysiaTime.parseJakimDateTime(parsedDate, item['syuruk'].toString());

    final rawImsak = item['imsak']?.toString();
    final imsak = (rawImsak != null && rawImsak.isNotEmpty)
        ? MalaysiaTime.parseJakimDateTime(parsedDate, rawImsak)
        : fajr.subtract(const Duration(minutes: 10));

    final rawDhuha = item['dhuha']?.toString();
    final dhuha = (rawDhuha != null && rawDhuha.isNotEmpty)
        ? MalaysiaTime.parseJakimDateTime(parsedDate, rawDhuha)
        : syuruk.add(const Duration(minutes: 25));

    return DailyPrayerTime(
      zone: zone.toUpperCase(),
      dateIso: dateIso,
      hijri: (item['hijri'] ?? '').toString().trim(),
      dayName: MalaysiaTime.malayWeekday(parsedDate.weekday),
      imsak: imsak,
      fajr: fajr,
      syuruk: syuruk,
      dhuha: dhuha,
      dhuhr: MalaysiaTime.parseJakimDateTime(parsedDate, item['dhuhr'].toString()),
      asr: MalaysiaTime.parseJakimDateTime(parsedDate, item['asr'].toString()),
      maghrib: MalaysiaTime.parseJakimDateTime(parsedDate, item['maghrib'].toString()),
      isha: MalaysiaTime.parseJakimDateTime(parsedDate, item['isha'].toString()),
      bearing: bearing,
      source: 'JAKIM e-Solat (Rasmi)',
      syncedAt: syncedAt,
    );
  }

  /// Parse satu objek dari respons fallback `api.waktusolat.app/v2/solat/{zone}`.
  factory DailyPrayerTime.fromWaktuSolatV2Json(
    Map<String, dynamic> item, {
    required String zone,
    required int year,
    required int monthNumber,
    required DateTime syncedAt,
  }) {
    final day = (item['day'] as num).toInt();
    final dateOnly = DateTime(year, monthNumber, day);
    final fajr = MalaysiaTime.fromUnixSeconds((item['fajr'] as num).toInt());
    final syuruk = MalaysiaTime.fromUnixSeconds((item['syuruk'] as num).toInt());
    final imsak = item['imsak'] != null
        ? MalaysiaTime.fromUnixSeconds((item['imsak'] as num).toInt())
        : fajr.subtract(const Duration(minutes: 10));
    final dhuha = item['dhuha'] != null
        ? MalaysiaTime.fromUnixSeconds((item['dhuha'] as num).toInt())
        : syuruk.add(const Duration(minutes: 25));

    return DailyPrayerTime(
      zone: zone.toUpperCase(),
      dateIso: MalaysiaTime.formatIsoDate(dateOnly),
      hijri: (item['hijri'] ?? '').toString().trim(),
      dayName: MalaysiaTime.malayWeekday(dateOnly.weekday),
      imsak: imsak,
      fajr: fajr,
      syuruk: syuruk,
      dhuha: dhuha,
      dhuhr: MalaysiaTime.fromUnixSeconds((item['dhuhr'] as num).toInt()),
      asr: MalaysiaTime.fromUnixSeconds((item['asr'] as num).toInt()),
      maghrib: MalaysiaTime.fromUnixSeconds((item['maghrib'] as num).toInt()),
      isha: MalaysiaTime.fromUnixSeconds((item['isha'] as num).toInt()),
      bearing: null,
      source: 'WaktuSolat API (Data JAKIM)',
      syncedAt: syncedAt,
    );
  }

  Map<String, dynamic> toDbRow() {
    return {
      'zone': zone,
      'date_iso': dateIso,
      'hijri': hijri,
      'day_name': dayName,
      'imsak': imsak.toIso8601String(),
      'fajr': fajr.toIso8601String(),
      'syuruk': syuruk.toIso8601String(),
      'dhuha': dhuha.toIso8601String(),
      'dhuhr': dhuhr.toIso8601String(),
      'asr': asr.toIso8601String(),
      'maghrib': maghrib.toIso8601String(),
      'isha': isha.toIso8601String(),
      'bearing': bearing,
      'source': source,
      'synced_at': syncedAt.toIso8601String(),
    };
  }

  factory DailyPrayerTime.fromDbRow(Map<String, dynamic> row) {
    return DailyPrayerTime(
      zone: row['zone'] as String,
      dateIso: row['date_iso'] as String,
      hijri: row['hijri'] as String,
      dayName: row['day_name'] as String,
      imsak: DateTime.parse(row['imsak'] as String),
      fajr: DateTime.parse(row['fajr'] as String),
      syuruk: DateTime.parse(row['syuruk'] as String),
      dhuha: DateTime.parse(row['dhuha'] as String),
      dhuhr: DateTime.parse(row['dhuhr'] as String),
      asr: DateTime.parse(row['asr'] as String),
      maghrib: DateTime.parse(row['maghrib'] as String),
      isha: DateTime.parse(row['isha'] as String),
      bearing: row['bearing'] as String?,
      source: row['source'] as String,
      syncedAt: DateTime.parse(row['synced_at'] as String),
    );
  }
}
