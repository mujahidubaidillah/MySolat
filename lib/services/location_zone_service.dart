import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../models/jakim_zone.dart';
import 'jakim_api_service.dart';

/// Hasil lengkap pengesanan lokasi GPS + pemetaan zon JAKIM.
class DetectedLocationResult {
  final JakimZone zone;
  final double latitude;
  final double longitude;
  final String? localityName;
  final bool resolvedByPolygonApi;
  final String resolutionMethod;

  const DetectedLocationResult({
    required this.zone,
    required this.latitude,
    required this.longitude,
    this.localityName,
    required this.resolvedByPolygonApi,
    required this.resolutionMethod,
  });
}

/// Servis lokasi GPS, pemetaan tepat koordinat -> Zon Rasmi JAKIM,
/// dan pengiraan arah Kiblat & jarak ke Kaabah (Makkah).
class LocationZoneService {
  /// Koordinat rasmi Kaabah, Masjidil Haram, Makkah.
  static const double kaabahLatitude = 21.422487;
  static const double kaabahLongitude = 39.826206;

  final JakimApiService apiService;
  List<JakimZone> _zonesCache = const [];

  LocationZoneService({required this.apiService});

  /// Muatkan senarai penuh 69 zon rasmi JAKIM daripada aset JSON offline.
  Future<List<JakimZone>> loadAllZones() async {
    if (_zonesCache.isNotEmpty) return _zonesCache;
    final raw = await rootBundle.loadString('assets/data/jakim_zones.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _zonesCache = list
        .whereType<Map<String, dynamic>>()
        .map(JakimZone.fromJson)
        .toList();
    return _zonesCache;
  }

  /// Cari objek [JakimZone] mengikut kod (cth: 'WLY01').
  Future<JakimZone?> findZoneByCode(String code) async {
    final zones = await loadAllZones();
    final target = code.trim().toUpperCase();
    for (final z in zones) {
      if (z.code == target) return z;
    }
    return null;
  }

  /// Semak dan minta kebenaran GPS serta dapatkan posisi berketepatan tinggi.
  Future<Position> getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception(
        'Perkhidmatan lokasi (GPS) dimatikan. Sila aktifkan GPS pada telefon anda.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception(
          'Kebenaran lokasi ditolak. Anda masih boleh memilih zon JAKIM secara manual.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Kebenaran lokasi disekat kekal. Sila benarkan lokasi dalam Tetapan peranti.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
  }

  /// Kesan lokasi GPS semasa dan petakan ke Zon Rasmi JAKIM yang paling tepat.
  ///
  /// Strategi berlapis:
  /// 1. Semakan sempadan poligon rasmi via `api.waktusolat.app/zones/{lat}/{lng}`.
  /// 2. Reverse Geocoding (nama bandar/daerah/negeri) untuk paparan lokasi tepat
  ///    serta sebagai sandaran offline jika internet tiada.
  Future<DetectedLocationResult> detectCurrentJakimZone() async {
    final position = await getCurrentPosition();
    return resolveCoordinatesToZone(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  Future<DetectedLocationResult> resolveCoordinatesToZone({
    required double latitude,
    required double longitude,
  }) async {
    final zones = await loadAllZones();
    String? localityName;
    String? adminState;
    String? subAdminDistrict;

    // 1. Reverse geocoding untuk nama kawasan semasa pengguna
    try {
      final placemarks =
          await Geocoding().placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        adminState = p.administrativeArea;
        subAdminDistrict = p.subAdministrativeArea ?? p.locality;
        final parts = [
          p.locality,
          p.subAdministrativeArea,
          p.administrativeArea,
        ]
            .where((s) => s != null && s.trim().isNotEmpty)
            .map((s) => s!.trim())
            .toSet()
            .toList();
        if (parts.isNotEmpty) {
          localityName = parts.take(2).join(', ');
        }
      }
    } catch (_) {
      // Abaikan jika reverse geocoding tidak tersedia (offline / emulator)
    }

    // 2. Utama: Sempadan Poligon Rasmi JAKIM
    try {
      final lookup = await apiService.lookupZoneByGps(latitude, longitude);
      if (lookup != null) {
        final matched = await findZoneByCode(lookup.zoneCode);
        if (matched != null) {
          return DetectedLocationResult(
            zone: matched,
            latitude: latitude,
            longitude: longitude,
            localityName: localityName ?? lookup.district ?? matched.negeri,
            resolvedByPolygonApi: true,
            resolutionMethod: 'GPS Poligon Sempadan JAKIM',
          );
        }
      }
    } catch (_) {
      // Jatuh ke sandaran pemadanan nama daerah/negeri offline
    }

    // 3. Sandaran Offline: Padanan nama daerah & negeri dari reverse geocoding
    final offlineMatched = matchZoneByPlaceNames(
      zones: zones,
      stateName: adminState,
      districtName: subAdminDistrict ?? localityName,
    );
    if (offlineMatched != null) {
      return DetectedLocationResult(
        zone: offlineMatched,
        latitude: latitude,
        longitude: longitude,
        localityName: localityName ?? offlineMatched.negeri,
        resolvedByPolygonApi: false,
        resolutionMethod: 'GPS Padanan Daerah Offline',
      );
    }

    // 4. Fallback terakhir: Kuala Lumpur (WLY01)
    final fallbackZone = await findZoneByCode('WLY01') ?? zones.first;
    return DetectedLocationResult(
      zone: fallbackZone,
      latitude: latitude,
      longitude: longitude,
      localityName: localityName ?? 'Kuala Lumpur',
      resolvedByPolygonApi: false,
      resolutionMethod: 'Zon Lalai Malaysia (Luar Liputan)',
    );
  }

  /// Pemadanan offline kod zon berdasarkan nama negeri dan daerah/bandar.
  static JakimZone? matchZoneByPlaceNames({
    required List<JakimZone> zones,
    String? stateName,
    String? districtName,
  }) {
    final normState = _normalize(stateName ?? '');
    final normDistrict = _normalize(districtName ?? '');
    if (normState.isEmpty && normDistrict.isEmpty) return null;

    // Semak padanan khusus Kuala Lumpur / Putrajaya / Labuan
    if (normState.contains('kuala lumpur') ||
        normDistrict.contains('kuala lumpur') ||
        normState.contains('putrajaya') ||
        normDistrict.contains('putrajaya')) {
      return zones.where((z) => z.code == 'WLY01').firstOrNull;
    }
    if (normState.contains('labuan') || normDistrict.contains('labuan')) {
      return zones.where((z) => z.code == 'WLY02').firstOrNull;
    }

    final stateCandidates = normState.isEmpty
        ? zones
        : zones.where((z) {
            final zn = _normalize(z.negeri);
            return zn.contains(normState) ||
                normState.contains(zn) ||
                (normState.contains('penang') && zn.contains('pulau pinang')) ||
                (normState.contains('malacca') && zn.contains('melaka'));
          }).toList();

    final pool = stateCandidates.isNotEmpty ? stateCandidates : zones;

    if (normDistrict.isNotEmpty) {
      for (final z in pool) {
        final zd = _normalize(z.daerah);
        if (zd.contains(normDistrict)) return z;
        // Semak setiap perkataan utama pada daerah
        for (final token in normDistrict.split(' ')) {
          if (token.length >= 4 && zd.contains(token)) {
            return z;
          }
        }
      }
    }

    return stateCandidates.isNotEmpty ? stateCandidates.first : null;
  }

  static String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Mengira arah Kiblat (bearing dari Utara sebenar, 0°..360°)
  /// menggunakan formula sfera Great-Circle tepat ke Kaabah.
  static double calculateQiblaBearing(double latitude, double longitude) {
    final lat1 = _degToRad(latitude);
    final lon1 = _degToRad(longitude);
    final lat2 = _degToRad(kaabahLatitude);
    final lon2 = _degToRad(kaabahLongitude);

    final dLon = lon2 - lon1;
    final y = math.sin(dLon);
    final x = math.cos(lat1) * math.tan(lat2) - math.sin(lat1) * math.cos(dLon);
    final bearingRad = math.atan2(y, x);
    return (_radToDeg(bearingRad) + 360.0) % 360.0;
  }

  /// Mengira jarak (km) dari koordinat pengguna ke Kaabah (formula Haversine).
  static double calculateDistanceToKaabahKm(double latitude, double longitude) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(kaabahLatitude - latitude);
    final dLon = _degToRad(kaabahLongitude - longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(latitude)) *
            math.cos(_degToRad(kaabahLatitude)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * math.pi / 180.0;
  static double _radToDeg(double rad) => rad * 180.0 / math.pi;
}
