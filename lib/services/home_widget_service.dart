import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/utils/hijri_helper.dart';
import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';
import '../models/fasting_info.dart';

enum HomeWidgetSize {
  compact,
  medium,
  large,
}

extension HomeWidgetSizeMeta on HomeWidgetSize {
  String get title {
    switch (this) {
      case HomeWidgetSize.compact:
        return 'Kompak (4×2)';
      case HomeWidgetSize.medium:
        return 'Sederhana (4×3)';
      case HomeWidgetSize.large:
        return 'Penuh + Puasa (4×4)';
    }
  }

  String get subtitle {
    switch (this) {
      case HomeWidgetSize.compact:
        return 'Grid padat 8 waktu (termasuk Imsak & Dhuha) + sorotan semasa';
      case HomeWidgetSize.medium:
        return 'Grid 2×4 lengkap dengan zon JAKIM, Hijri & waktu seterusnya';
      case HomeWidgetSize.large:
        return 'Senarai penuh 8 waktu + jalur waktu berpuasa (Imsak & Berbuka)';
    }
  }
}

/// Jambatan Flutter ↔ Widget Skrin Utama Natif (Android Material You Dynamic Color).
class HomeWidgetService {
  static const MethodChannel _channel =
      MethodChannel('my.noorsolat/home_widget');

  HomeWidgetService._();

  /// Menukar DateTime berangka Malaysia (UTC+8) kepada epoch milisaat UTC sebenar
  /// supaya perbandingan `System.currentTimeMillis()` pada widget Android tepat ke saat.
  static int malaysiaDateTimeToEpochMs(DateTime myt) {
    return DateTime.utc(
      myt.year,
      myt.month,
      myt.day,
      myt.hour,
      myt.minute,
      myt.second,
    ).subtract(MalaysiaTime.utcOffset).millisecondsSinceEpoch;
  }

  /// Membina payload lengkap bagi semua 3 saiz widget (termasuk semua 8 waktu:
  /// Imsak, Subuh, Syuruk, Dhuha, Zohor, Asar, Maghrib, Isyak).
  static Map<String, Object> buildPayload({
    required DailyPrayerTime today,
    required String zoneDisplayLabel,
    required DateTime nowMyt,
    FastingInfo? fasting,
  }) {
    final hijri = HijriHelper.parseJakimHijri(today.hijri) ??
        HijriHelper.fromGregorianFallback(today.date);
    final currentKey = today.currentPrayerKey(nowMyt).name;

    final fastingText = fasting != null
        ? 'Puasa: Imsak ${MalaysiaTime.formatTime12h(today.imsak)} • Berbuka ${MalaysiaTime.formatTime12h(today.maghrib)}'
        : 'Imsak ${MalaysiaTime.formatTime12h(today.imsak)} • Maghrib ${MalaysiaTime.formatTime12h(today.maghrib)}';

    return <String, Object>{
      'zone_label': zoneDisplayLabel,
      'hijri_label': '${hijri.formatted} • JAKIM',
      'fasting_summary': fastingText,
      'current_key': currentKey,
      'time_imsak': MalaysiaTime.formatTime12h(today.imsak),
      'time_fajr': MalaysiaTime.formatTime12h(today.fajr),
      'time_syuruk': MalaysiaTime.formatTime12h(today.syuruk),
      'time_dhuha': MalaysiaTime.formatTime12h(today.dhuha),
      'time_dhuhr': MalaysiaTime.formatTime12h(today.dhuhr),
      'time_asr': MalaysiaTime.formatTime12h(today.asr),
      'time_maghrib': MalaysiaTime.formatTime12h(today.maghrib),
      'time_isha': MalaysiaTime.formatTime12h(today.isha),
      'ms_imsak': malaysiaDateTimeToEpochMs(today.imsak),
      'ms_fajr': malaysiaDateTimeToEpochMs(today.fajr),
      'ms_syuruk': malaysiaDateTimeToEpochMs(today.syuruk),
      'ms_dhuha': malaysiaDateTimeToEpochMs(today.dhuha),
      'ms_dhuhr': malaysiaDateTimeToEpochMs(today.dhuhr),
      'ms_asr': malaysiaDateTimeToEpochMs(today.asr),
      'ms_maghrib': malaysiaDateTimeToEpochMs(today.maghrib),
      'ms_isha': malaysiaDateTimeToEpochMs(today.isha),
    };
  }

  /// Hantar data JAKIM terkini ke semua widget skrin utama natif.
  static Future<void> syncHomeWidgets({
    required DailyPrayerTime today,
    required String zoneDisplayLabel,
    required DateTime nowMyt,
    FastingInfo? fasting,
  }) async {
    final payload = buildPayload(
      today: today,
      zoneDisplayLabel: zoneDisplayLabel,
      nowMyt: nowMyt,
      fasting: fasting,
    );
    try {
      await _channel.invokeMethod<bool>('updateWidgetData', payload);
    } catch (e) {
      // Abaikan senyap pada persekitaran ujian / platform tanpa saluran widget
      debugPrint('Widget sync skipped: $e');
    }
  }

  /// Meminta launcher Android (API 26+) menyematkan widget saiz pilihan terus ke skrin utama.
  static Future<bool> requestPinWidget(HomeWidgetSize size) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestPinWidget',
        <String, String>{'size': size.name},
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}
