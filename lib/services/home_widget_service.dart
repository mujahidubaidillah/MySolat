import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/utils/hijri_helper.dart';
import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';
import '../models/fasting_info.dart';

/// 4 saiz Widget Skrin Utama MySolat yang sepadan dengan rekaan rujukan kaca beku:
/// 4x1 Mini Pill, 2x2 Kecil, 4x2 Sederhana (Utama), dan 4x4 Penuh.
enum HomeWidgetSize {
  miniPill,
  small,
  medium,
  large;

  String get title {
    switch (this) {
      case HomeWidgetSize.miniPill:
        return '4×1 Mini Pill (Kapsul)';
      case HomeWidgetSize.small:
        return '2×2 Kecil (Segi Empat)';
      case HomeWidgetSize.medium:
        return '4×2 Sederhana (Utama)';
      case HomeWidgetSize.large:
        return '4×4 Penuh (Papan Pemuka)';
    }
  }

  String get subtitle {
    switch (this) {
      case HomeWidgetSize.miniPill:
        return 'Kapsul ultra-padat • Lengkungan 5 waktu fardhu, teks Imsak/Syuruk/Dhuha & Kiblat';
      case HomeWidgetSize.small:
        return 'Segi empat kaca beku • Lengkungan 5 waktu, teks Imsak/Syuruk/Dhuha & tarikh Hijri';
      case HomeWidgetSize.medium:
        return 'Susun atur lebar utama • Lengkungan 5 waktu lapang, pil Imsak/Syuruk/Dhuha & footer penuh';
      case HomeWidgetSize.large:
        return 'Lengkungan 5 waktu + bar Imsak/Syuruk/Dhuha + grid 2×2 (Kiblat, Tarikh, Waktu Semasa, Seterusnya)';
    }
  }
}

/// 5 mod kaca beku adaptif untuk Widget Skrin Utama MySolat.
enum HomeWidgetMode {
  dark,
  auto,
  light,
  invisible,
  amoled;

  String get key => name;

  String get label {
    switch (this) {
      case HomeWidgetMode.dark:
        return 'Kaca Gelap';
      case HomeWidgetMode.auto:
        return 'Auto (Sistem)';
      case HomeWidgetMode.light:
        return 'Kaca Cerah';
      case HomeWidgetMode.invisible:
        return 'Ultra-Lutsinar';
      case HomeWidgetMode.amoled:
        return 'AMOLED';
    }
  }

  String get description {
    switch (this) {
      case HomeWidgetMode.dark:
        return 'Lalai — kaca biru-kelabu gelap lutsinar (~80%) dengan bingkai gradien sian-emas.';
      case HomeWidgetMode.auto:
        return 'Bertukar automatik antara Kaca Gelap dan Kaca Cerah mengikut tema sistem telefon.';
      case HomeWidgetMode.light:
        return 'Kaca putih-ais lutsinar (~80%) dengan teks gelap kontras tinggi untuk wallpaper cerah.';
      case HomeWidgetMode.invisible:
        return 'Lutsinar tinggi (~38%) di atas wallpaper dengan bayang teks tajam supaya sentiasa jelas.';
      case HomeWidgetMode.amoled:
        return 'Hitam tulen (#000000) untuk jimat bateri skrin OLED dengan aksen sian-emas bercahaya.';
    }
  }

  static HomeWidgetMode fromKey(String? raw) {
    return HomeWidgetMode.values.firstWhere(
      (m) => m.key == raw,
      orElse: () => HomeWidgetMode.dark,
    );
  }
}

/// 8 pilihan tema warna aksen gradien & reticle untuk Widget Skrin Utama MySolat.
enum HomeWidgetColorPreset {
  cyanGold,
  emerald,
  royalGold,
  oceanBlue,
  madinahTeal,
  plumRose,
  terracotta,
  auto;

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
      case HomeWidgetColorPreset.cyanGold:
        return 'Sian & Emas';
      case HomeWidgetColorPreset.emerald:
        return 'Zamrud';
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
      case HomeWidgetColorPreset.auto:
        return 'Asal Kaca';
    }
  }

  int get primaryColorHex {
    switch (this) {
      case HomeWidgetColorPreset.cyanGold:
        return 0xFF67E8F9;
      case HomeWidgetColorPreset.auto:
        return 0xFF0891B2;
      case HomeWidgetColorPreset.emerald:
        return 0xFF34D399;
      case HomeWidgetColorPreset.royalGold:
        return 0xFFFDE047;
      case HomeWidgetColorPreset.oceanBlue:
        return 0xFF38BDF8;
      case HomeWidgetColorPreset.madinahTeal:
        return 0xFF2DD4BF;
      case HomeWidgetColorPreset.plumRose:
        return 0xFFC084FC;
      case HomeWidgetColorPreset.terracotta:
        return 0xFFFB923C;
    }
  }

  int get secondaryColorHex {
    switch (this) {
      case HomeWidgetColorPreset.cyanGold:
        return 0xFFFCD34D;
      case HomeWidgetColorPreset.auto:
        return 0xFFFCD34D;
      case HomeWidgetColorPreset.emerald:
        return 0xFFFCD34D;
      case HomeWidgetColorPreset.royalGold:
        return 0xFFF59E0B;
      case HomeWidgetColorPreset.oceanBlue:
        return 0xFF93C5FD;
      case HomeWidgetColorPreset.madinahTeal:
        return 0xFF99F6E4;
      case HomeWidgetColorPreset.plumRose:
        return 0xFFF472B6;
      case HomeWidgetColorPreset.terracotta:
        return 0xFFFCD34D;
    }
  }

  static HomeWidgetColorPreset fromKey(String? raw) {
    return HomeWidgetColorPreset.values.firstWhere(
      (c) => c.key == raw,
      orElse: () => HomeWidgetColorPreset.cyanGold,
    );
  }
}

/// Jambatan Flutter ↔ Widget Skrin Utama Natif MySolat
/// (4 saiz kaca beku: 4x1 Mini Pill, 2x2 Kecil, 4x2 Sederhana, 4x4 Penuh;
///  5 mod kaca adaptif; 8 pilihan aksen warna).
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

  /// Membina payload lengkap bagi kesemua 4 saiz widget kaca beku:
  /// - 5 waktu solat fardhu untuk lengkungan orbit (Subuh, Zohor, Asar, Maghrib, Isyak)
  /// - Waktu tambahan teks sahaja (Imsak, Syuruk, Dhuha)
  /// - Tarikh Hijri + Masihi ringkas, zon & lokasi, arah Kiblat, serta mod & warna.
  static Map<String, Object> buildPayload({
    required DailyPrayerTime today,
    DailyPrayerTime? tomorrow,
    required String zoneDisplayLabel,
    String? zoneCode,
    String? zoneLocation,
    required DateTime nowMyt,
    FastingInfo? fasting,
    double qiblaBearingDegrees = 292.5,
    HomeWidgetMode mode = HomeWidgetMode.dark,
    HomeWidgetColorPreset colorPreset = HomeWidgetColorPreset.cyanGold,
  }) {
    final hijri = HijriHelper.parseJakimHijri(today.hijri) ??
        HijriHelper.fromGregorianFallback(today.date);
    final currentKey = today.currentPrayerKey(nowMyt).name;

    final parts = zoneDisplayLabel.split('•').map((e) => e.trim()).toList();
    final resolvedCode = (zoneCode != null && zoneCode.trim().isNotEmpty)
        ? zoneCode.trim()
        : (parts.isNotEmpty ? parts.first : 'WLY01');
    final resolvedLoc = (zoneLocation != null && zoneLocation.trim().isNotEmpty)
        ? zoneLocation.trim()
        : (parts.length > 1 ? parts.sublist(1).join(' • ') : 'Kuala Lumpur');

    final fastingText = fasting != null
        ? 'Imsak: ${MalaysiaTime.formatTime12h(today.imsak)} • Syuruk: ${MalaysiaTime.formatTime12h(today.syuruk)} • Dhuha: ${MalaysiaTime.formatTime12h(today.dhuha)}'
        : 'Imsak: ${MalaysiaTime.formatTime12h(today.imsak)} • Syuruk: ${MalaysiaTime.formatTime12h(today.syuruk)} • Dhuha: ${MalaysiaTime.formatTime12h(today.dhuha)}';

    final qiblaText = '${qiblaBearingDegrees.round()}° BL';
    final dateMalayFull = MalaysiaTime.formatFullMalayDate(today.date);
    final dateMalayShort = MalaysiaTime.formatShortMalayDate(today.date);
    final tomorrowFajrMs = tomorrow != null
        ? malaysiaDateTimeToEpochMs(tomorrow.fajr)
        : malaysiaDateTimeToEpochMs(today.fajr.add(const Duration(days: 1)));

    return <String, Object>{
      'zone_code': resolvedCode,
      'zone_location': resolvedLoc,
      'zone_label': zoneDisplayLabel,
      'hijri_date': hijri.formatted,
      'hijri_label': '${hijri.formatted} • JAKIM',
      'date_malay': dateMalayFull,
      'date_malay_short': dateMalayShort,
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
      'ms_fajr_tomorrow': tomorrowFajrMs,
    };
  }

  /// Hantar data JAKIM terkini + mod kaca & warna ke semua widget skrin utama natif.
  static Future<void> syncHomeWidgets({
    required DailyPrayerTime today,
    DailyPrayerTime? tomorrow,
    required String zoneDisplayLabel,
    String? zoneCode,
    String? zoneLocation,
    required DateTime nowMyt,
    FastingInfo? fasting,
    double qiblaBearingDegrees = 292.5,
    HomeWidgetMode mode = HomeWidgetMode.dark,
    HomeWidgetColorPreset colorPreset = HomeWidgetColorPreset.cyanGold,
  }) async {
    final payload = buildPayload(
      today: today,
      tomorrow: tomorrow,
      zoneDisplayLabel: zoneDisplayLabel,
      zoneCode: zoneCode,
      zoneLocation: zoneLocation,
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
