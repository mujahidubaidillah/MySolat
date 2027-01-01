import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/utils/hijri_helper.dart';
import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';
import '../models/fasting_info.dart';

enum HomeWidgetSize {
  strip,
  mini,
  compact,
  medium,
  large,
}

extension HomeWidgetSizeMeta on HomeWidgetSize {
  String get title {
    switch (this) {
      case HomeWidgetSize.strip:
        return 'Bar Nipis (4×1)';
      case HomeWidgetSize.mini:
        return 'Mini (2×2)';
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
      case HomeWidgetSize.strip:
        return 'Bar kapsul langsing • Waktu semasa, garis masa 8 waktu, Imsak & Dhuha';
      case HomeWidgetSize.mini:
        return 'Lengkungan langit mini • Waktu semasa bercahaya, Imsak, Dhuha & Kiblat';
      case HomeWidgetSize.compact:
        return 'Lengkungan langit penuh 8 waktu JAKIM termasuk Imsak & Dhuha';
      case HomeWidgetSize.medium:
        return 'Lengkungan 8 waktu JAKIM + jalur waktu berpuasa (Imsak & Berbuka)';
      case HomeWidgetSize.large:
        return 'Paparan lengkap 8 waktu + jalur puasa + kad Kiblat & tarikh Hijri';
    }
  }
}

enum HomeWidgetMode {
  auto,
  dark,
  light,
  amoled,
  invisible,
}

extension HomeWidgetModeMeta on HomeWidgetMode {
  String get key => name;

  String get label {
    switch (this) {
      case HomeWidgetMode.auto:
        return 'Ikut Telefon';
      case HomeWidgetMode.dark:
        return 'Mod Gelap';
      case HomeWidgetMode.light:
        return 'Mod Cerah';
      case HomeWidgetMode.amoled:
        return 'AMOLED';
      case HomeWidgetMode.invisible:
        return 'Tembus Pandang';
    }
  }

  String get description {
    switch (this) {
      case HomeWidgetMode.auto:
        return 'Automatik ikut Material You & Mod Gelap/Cerah telefon';
      case HomeWidgetMode.dark:
        return 'Latar gelap elegan dengan cahaya langit & sorotan waktu semasa';
      case HomeWidgetMode.light:
        return 'Latar putih bersih berkilau emas lembut untuk wallpaper cerah';
      case HomeWidgetMode.amoled:
        return 'Hitam tulen #000000 jimat bateri skrin OLED & kontras tinggi';
      case HomeWidgetMode.invisible:
        return 'Lutsinar (Invisible) terapung terus di atas wallpaper telefon anda';
    }
  }
}

enum HomeWidgetColorPreset {
  auto,
  emerald,
  cyanGold,
  royalGold,
  oceanBlue,
  madinahTeal,
  plumRose,
  terracotta,
}

extension HomeWidgetColorPresetMeta on HomeWidgetColorPreset {
  String get key {
    switch (this) {
      case HomeWidgetColorPreset.auto:
        return 'auto';
      case HomeWidgetColorPreset.emerald:
        return 'emerald';
      case HomeWidgetColorPreset.cyanGold:
        return 'cyan_gold';
      case HomeWidgetColorPreset.royalGold:
        return 'royal_gold';
      case HomeWidgetColorPreset.oceanBlue:
        return 'ocean_blue';
      case HomeWidgetColorPreset.madinahTeal:
        return 'madinah_teal';
      case HomeWidgetColorPreset.plumRose:
        return 'plum_rose';
      case HomeWidgetColorPreset.terracotta:
        return 'terracotta';
    }
  }

  String get label {
    switch (this) {
      case HomeWidgetColorPreset.auto:
        return 'Ikut UI';
      case HomeWidgetColorPreset.emerald:
        return 'Zamrud';
      case HomeWidgetColorPreset.cyanGold:
        return 'Sian & Emas';
      case HomeWidgetColorPreset.royalGold:
        return 'Emas Diraja';
      case HomeWidgetColorPreset.oceanBlue:
        return 'Biru Langit';
      case HomeWidgetColorPreset.madinahTeal:
        return 'Hijau Nabawi';
      case HomeWidgetColorPreset.plumRose:
        return 'Ungu Senja';
      case HomeWidgetColorPreset.terracotta:
        return 'Songket Emas';
    }
  }

  int get primaryColorHex {
    switch (this) {
      case HomeWidgetColorPreset.auto:
        return 0xFF0B6E53;
      case HomeWidgetColorPreset.emerald:
        return 0xFF10B981;
      case HomeWidgetColorPreset.cyanGold:
        return 0xFF38E8D6;
      case HomeWidgetColorPreset.royalGold:
        return 0xFFF5B700;
      case HomeWidgetColorPreset.oceanBlue:
        return 0xFF38BDF8;
      case HomeWidgetColorPreset.madinahTeal:
        return 0xFF14B8A6;
      case HomeWidgetColorPreset.plumRose:
        return 0xFFA855F7;
      case HomeWidgetColorPreset.terracotta:
        return 0xFFFB923C;
    }
  }

  int get secondaryColorHex {
    switch (this) {
      case HomeWidgetColorPreset.auto:
        return 0xFFD4A017;
      case HomeWidgetColorPreset.emerald:
        return 0xFFFCD34D;
      case HomeWidgetColorPreset.cyanGold:
        return 0xFFF5C451;
      case HomeWidgetColorPreset.royalGold:
        return 0xFFFDE68A;
      case HomeWidgetColorPreset.oceanBlue:
        return 0xFF93C5FD;
      case HomeWidgetColorPreset.madinahTeal:
        return 0xFF5EEAD4;
      case HomeWidgetColorPreset.plumRose:
        return 0xFFF472B6;
      case HomeWidgetColorPreset.terracotta:
        return 0xFFFCD34D;
    }
  }
}

/// Jambatan Flutter ↔ Widget Skrin Utama Natif MySolat
/// (5 saiz, 5 mod termasuk Tembus Pandang/Invisible, dan 8 tema warna pilihan).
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

  /// Membina payload lengkap bagi semua 5 saiz widget (termasuk semua 8 waktu:
  /// Imsak, Subuh, Syuruk, Dhuha, Zohor, Asar, Maghrib, Isyak).
  static Map<String, Object> buildPayload({
    required DailyPrayerTime today,
    required String zoneDisplayLabel,
    required DateTime nowMyt,
    FastingInfo? fasting,
    double qiblaBearingDegrees = 292.5,
    HomeWidgetMode mode = HomeWidgetMode.auto,
    HomeWidgetColorPreset colorPreset = HomeWidgetColorPreset.auto,
  }) {
    final hijri = HijriHelper.parseJakimHijri(today.hijri) ??
        HijriHelper.fromGregorianFallback(today.date);
    final currentKey = today.currentPrayerKey(nowMyt).name;

    final fastingText = fasting != null
        ? 'Puasa: Imsak ${MalaysiaTime.formatTime12h(today.imsak)} • Berbuka ${MalaysiaTime.formatTime12h(today.maghrib)}'
        : 'Imsak ${MalaysiaTime.formatTime12h(today.imsak)} • Berbuka ${MalaysiaTime.formatTime12h(today.maghrib)}';

    final qiblaText = '${qiblaBearingDegrees.round()}° BL';
    final dateMalay = MalaysiaTime.formatFullMalayDate(today.date);

    return <String, Object>{
      'zone_label': zoneDisplayLabel,
      'hijri_label': '${hijri.formatted} • JAKIM',
      'date_malay': dateMalay,
      'qibla_label': qiblaText,
      'fasting_summary': fastingText,
      'current_key': currentKey,
      'widget_theme_mode': mode.key,
      'widget_color_preset': colorPreset.key,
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

  /// Hantar data JAKIM terkini + mod & warna ke semua widget skrin utama natif.
  static Future<void> syncHomeWidgets({
    required DailyPrayerTime today,
    required String zoneDisplayLabel,
    required DateTime nowMyt,
    FastingInfo? fasting,
    double qiblaBearingDegrees = 292.5,
    HomeWidgetMode mode = HomeWidgetMode.auto,
    HomeWidgetColorPreset colorPreset = HomeWidgetColorPreset.auto,
  }) async {
    final payload = buildPayload(
      today: today,
      zoneDisplayLabel: zoneDisplayLabel,
      nowMyt: nowMyt,
      fasting: fasting,
      qiblaBearingDegrees: qiblaBearingDegrees,
      mode: mode,
      colorPreset: colorPreset,
    );
    try {
      await _channel.invokeMethod<bool>('updateWidgetData', payload);
    } catch (e) {
      debugPrint('Widget sync skipped: $e');
    }
  }

  /// Kemas kini mod paparan & tema warna widget secara serta-merta.
  static Future<void> setWidgetStyle({
    required HomeWidgetMode mode,
    required HomeWidgetColorPreset colorPreset,
  }) async {
    try {
      await _channel.invokeMethod<bool>(
        'setWidgetStyle',
        <String, String>{
          'mode': mode.key,
          'colorPreset': colorPreset.key,
        },
      );
    } catch (e) {
      debugPrint('setWidgetStyle skipped: $e');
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
