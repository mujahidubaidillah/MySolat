import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';

class JakimSyncResult {
  final List<DailyPrayerTime> days;
  final String source;
  final DateTime syncedAt;
  final String? bearing;

  const JakimSyncResult({
    required this.days,
    required this.source,
    required this.syncedAt,
    this.bearing,
  });
}

class GpsZoneLookupResult {
  final String zoneCode;
  final String? state;
  final String? district;

  const GpsZoneLookupResult({
    required this.zoneCode,
    this.state,
    this.district,
  });
}

/// Servis komunikasi terus ke Portal Rasmi e-Solat JAKIM dengan sandaran
/// (fallback) ke api.waktusolat.app (data rasmi JAKIM) serta pemetaan GPS -> Zon JAKIM.
class JakimApiService {
  static const String _jakimBaseUrl =
      'https://www.e-solat.gov.my/index.php?r=esolatApi/takwimsolat';
  static const String _mirrorBaseUrl = 'https://api.waktusolat.app';

  final http.Client _client;
  final Duration timeout;

  JakimApiService({
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client();

  /// Menarik jadual waktu solat terkini terus daripada JAKIM e-Solat untuk [zone].
  ///
  /// Secara lalai menarik tempoh sebulan (`period=month`) supaya aplikasi mempunyai
  /// jadual tepat harian dan bulanan, dan sekiranya diminta [year] / [month]
  /// tertentu (cth. bila melayari bulan lain di Kalendar Hijri), akan terus
  /// mendapatkan data JAKIM untuk bulan tersebut.
  Future<JakimSyncResult> fetchMonthlyPrayerTimes({
    required String zone,
    int? year,
    int? month,
  }) async {
    final normalizedZone = zone.trim().toUpperCase();
    final nowMyt = MalaysiaTime.now();
    final targetYear = year ?? nowMyt.year;
    final targetMonth = month ?? nowMyt.month;
    final isCurrentMonth =
        targetYear == nowMyt.year && targetMonth == nowMyt.month;

    // 1. Sumber Utama: JAKIM e-Solat rasmi (terus dari e-solat.gov.my)
    try {
      if (isCurrentMonth) {
        final direct = await _fetchFromJakimDirect(
          zone: normalizedZone,
          period: 'month',
        );
        if (direct.days.isNotEmpty) return direct;
      } else {
        final directRange = await _fetchFromJakimDuration(
          zone: normalizedZone,
          year: targetYear,
          month: targetMonth,
        );
        if (directRange.days.isNotEmpty) return directRange;
      }
    } catch (_) {
      // Jatuh ke sumber sandaran (mirror rasmi data JAKIM) di bawah
    }

    // 2. Sumber Sandaran: api.waktusolat.app (sumber data e-Solat JAKIM)
    return _fetchFromMirrorV2(
      zone: normalizedZone,
      year: targetYear,
      month: targetMonth,
    );
  }

  /// Semakan pantas terus ke JAKIM e-Solat bagi hari ini (`period=today`) untuk
  /// memastikan waktu solat hari semasa 100% terkini.
  Future<DailyPrayerTime?> fetchTodayDirect(String zone) async {
    final normalizedZone = zone.trim().toUpperCase();
    final result = await _fetchFromJakimDirect(
      zone: normalizedZone,
      period: 'today',
    );
    return result.days.isNotEmpty ? result.days.first : null;
  }

  Future<JakimSyncResult> _fetchFromJakimDirect({
    required String zone,
    required String period,
  }) async {
    final uri = Uri.parse('$_jakimBaseUrl&period=$period&zone=$zone');
    final response = await _client.get(uri, headers: {
      'Accept': 'application/json',
      'User-Agent': 'NoorSolat-Malaysia/1.0',
    }).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('JAKIM e-Solat gagal (HTTP ${response.statusCode})');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final status = (decoded['status'] ?? '').toString();
    if (!status.toUpperCase().startsWith('OK')) {
      throw Exception('Respons JAKIM tidak sah: $status');
    }

    final bearing = _decodeHtmlEntities(decoded['bearing']?.toString());
    final rawList = (decoded['prayerTime'] as List<dynamic>? ?? []);
    final syncedAt = MalaysiaTime.now();

    final days = rawList
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => DailyPrayerTime.fromJakimJson(
            item,
            zone: zone,
            bearing: bearing,
            syncedAt: syncedAt,
          ),
        )
        .toList();

    return JakimSyncResult(
      days: days,
      source: 'JAKIM e-Solat (Rasmi)',
      syncedAt: syncedAt,
      bearing: bearing,
    );
  }

  Future<JakimSyncResult> _fetchFromJakimDuration({
    required String zone,
    required int year,
    required int month,
  }) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 0);
    final uri = Uri.parse('$_jakimBaseUrl&period=duration&zone=$zone');
    final response = await _client.post(
      uri,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        'Accept': 'application/json',
        'User-Agent': 'NoorSolat-Malaysia/1.0',
      },
      body: {
        'datestart': MalaysiaTime.formatIsoDate(start),
        'dateend': MalaysiaTime.formatIsoDate(end),
      },
    ).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('JAKIM duration gagal (HTTP ${response.statusCode})');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final bearing = _decodeHtmlEntities(decoded['bearing']?.toString());
    final rawList = (decoded['prayerTime'] as List<dynamic>? ?? []);
    final syncedAt = MalaysiaTime.now();

    final days = rawList
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => DailyPrayerTime.fromJakimJson(
            item,
            zone: zone,
            bearing: bearing,
            syncedAt: syncedAt,
          ),
        )
        .toList();

    return JakimSyncResult(
      days: days,
      source: 'JAKIM e-Solat (Rasmi)',
      syncedAt: syncedAt,
      bearing: bearing,
    );
  }

  Future<JakimSyncResult> _fetchFromMirrorV2({
    required String zone,
    required int year,
    required int month,
  }) async {
    final uri = Uri.parse('$_mirrorBaseUrl/v2/solat/$zone?year=$year&month=$month');
    final response = await _client.get(uri, headers: {
      'Accept': 'application/json',
      'User-Agent': 'NoorSolat-Malaysia/1.0',
    }).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('API sandaran WaktuSolat gagal (HTTP ${response.statusCode})');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final resYear = (decoded['year'] as num?)?.toInt() ?? year;
    final resMonth = (decoded['month_number'] as num?)?.toInt() ?? month;
    final rawPrayers = (decoded['prayers'] as List<dynamic>? ?? []);
    final syncedAt = MalaysiaTime.now();

    final days = rawPrayers
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => DailyPrayerTime.fromWaktuSolatV2Json(
            item,
            zone: zone,
            year: resYear,
            monthNumber: resMonth,
            syncedAt: syncedAt,
          ),
        )
        .toList();

    return JakimSyncResult(
      days: days,
      source: 'WaktuSolat API (Data JAKIM)',
      syncedAt: syncedAt,
    );
  }

  /// Pemetaan koordinat GPS -> Kod Zon Rasmi JAKIM menggunakan sempadan poligon.
  ///
  /// Pulangkan null jika koordinat berada di luar Malaysia (HTTP 422) atau
  /// sambungan gagal.
  Future<GpsZoneLookupResult?> lookupZoneByGps(
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.parse('$_mirrorBaseUrl/zones/$latitude/$longitude');
    final response = await _client.get(uri, headers: {
      'Accept': 'application/json',
      'User-Agent': 'NoorSolat-Malaysia/1.0',
    }).timeout(timeout);

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final zoneCode = (decoded['zone'] ?? '').toString().trim().toUpperCase();
      if (zoneCode.isEmpty) return null;
      return GpsZoneLookupResult(
        zoneCode: zoneCode,
        state: decoded['state']?.toString(),
        district: decoded['district']?.toString(),
      );
    }
    return null;
  }

  static String? _decodeHtmlEntities(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    return input
        .replaceAll('&#176;', '°')
        .replaceAll('&deg;', '°')
        .replaceAll('&#8242;', '′')
        .replaceAll('&prime;', '′')
        .replaceAll('&#8243;', '″')
        .replaceAll('&Prime;', '″')
        .trim();
  }

  void dispose() {
    _client.close();
  }
}
