import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';
import '../models/fasting_info.dart';
import '../models/jakim_zone.dart';
import '../services/audio_control_service.dart';
import '../services/azan_notification_service.dart';
import '../services/home_widget_service.dart';
import '../services/jakim_api_service.dart';
import '../services/location_zone_service.dart';
import '../services/prayer_cache_db.dart';

/// Pengurus keadaan utama MySolat:
/// - Auto-GPS -> Zon Rasmi JAKIM
/// - Sync harian automatik daripada JAKIM e-Solat + cache SQLite offline
/// - Penjadualan semula notifikasi Azan & Puasa automatik apabila zon/hari berubah
/// - Jam langsung Malaysia (UTC+8) untuk kiraan undur Solat & Berbuka/Imsak
class AppStateProvider extends ChangeNotifier {
  static const String _prefZoneCode = 'active_zone_code';
  static const String _prefAutoGps = 'auto_gps_enabled';
  static const String _prefLocality = 'last_locality_name';
  static const String _prefLat = 'last_latitude';
  static const String _prefLng = 'last_longitude';
  static const String _prefResolutionMethod = 'last_resolution_method';
  static const String _prefSahurLead = 'sahur_lead_minutes';
  static const String _prefAzanVoice = 'selected_azan_voice';
  static const String _prefDedicatedSubuh = 'use_dedicated_subuh_azan';
  static const String _prefRespectSilent = 'respect_phone_silent_mode';
  static const String _prefEnableVibration = 'enable_vibration';
  static const String _prefAzanVolume = 'azan_volume';
  static const String _prefNotifVolume = 'notification_volume';
  static const String _prefPreReminder = 'pre_reminder_minutes';
  static const String _prefCompactText = 'compact_notification_text';
  static const String _prefWidgetMode = 'widget_theme_mode';
  static const String _prefWidgetColor = 'widget_color_preset';
  static const String _prefFavoriteDuas = 'favorite_doa_ids';
  static const String _prefArabicFontSize = 'arabic_font_size';

  final JakimApiService _apiService;
  final PrayerCacheDb _cacheDb;
  final LocationZoneService _locationService;
  final AzanNotificationService _notificationService;

  Timer? _clockTimer;
  String _lastLoadedDateIso = '';

  bool isInitializing = true;
  bool isSyncing = false;
  bool isDetectingGps = false;
  String? errorMessage;
  String? statusBanner;

  List<JakimZone> allZones = const [];
  JakimZone activeZone = const JakimZone(
    code: 'WLY01',
    negeri: 'Wilayah Persekutuan',
    daerah: 'Kuala Lumpur, Putrajaya',
  );
  bool autoGpsEnabled = true;
  String? localityName;
  String resolutionMethod = 'Zon Rasmi JAKIM';
  double latitude = 3.1390; // Lalai: Kuala Lumpur
  double longitude = 101.6869;

  DateTime currentMyt = MalaysiaTime.now();
  DailyPrayerTime? todayPrayer;
  DailyPrayerTime? tomorrowPrayer;
  Map<String, DailyPrayerTime> cachedDaysByIso = {};
  DateTime? lastSyncedAt;
  String dataSourceLabel = 'JAKIM e-Solat (Rasmi)';
  int scheduledNotificationsCount = 0;

  NotificationSettings notificationSettings = NotificationSettings.defaults();
  DeviceAudioState deviceAudioState = DeviceAudioState.fallback;
  HomeWidgetMode widgetMode = HomeWidgetMode.dark;
  HomeWidgetColorPreset widgetColorPreset = HomeWidgetColorPreset.cyanGold;
  Set<String> favoriteDoaIds = {};
  double arabicFontSize = 24.0;

  AppStateProvider({
    JakimApiService? apiService,
    PrayerCacheDb? cacheDb,
    LocationZoneService? locationService,
    AzanNotificationService? notificationService,
  })  : _apiService = apiService ?? JakimApiService(),
        _cacheDb = cacheDb ?? PrayerCacheDb(),
        _locationService = locationService ??
            LocationZoneService(apiService: apiService ?? JakimApiService()),
        _notificationService =
            notificationService ?? AzanNotificationService();

  /// Info puasa harian terkini (Sahur, Imsak, Subuh, Maghrib/Berbuka & status Hijri).
  FastingInfo? get fastingInfo {
    final today = todayPrayer;
    if (today == null) return null;
    return FastingInfo.fromPrayerTimes(
      today: today,
      tomorrow: tomorrowPrayer,
      now: currentMyt,
      sahurLeadMinutes: notificationSettings.sahurLeadMinutes,
    );
  }

  /// Waktu solat seterusnya berbanding masa semasa MYT (termasuk Subuh esok selepas Isyak).
  PrayerEntry? get nextPrayerEntry {
    final today = todayPrayer;
    if (today == null) return null;
    final nextToday = today.nextPrayer(currentMyt);
    if (nextToday != null) return nextToday;
    if (tomorrowPrayer != null) {
      return PrayerEntry(key: PrayerKey.fajr, time: tomorrowPrayer!.fajr);
    }
    return PrayerEntry(
      key: PrayerKey.fajr,
      time: today.fajr.add(const Duration(days: 1)),
    );
  }

  Duration get countdownToNextPrayer {
    final next = nextPrayerEntry;
    if (next == null) return Duration.zero;
    final diff = next.time.difference(currentMyt);
    return diff.isNegative ? Duration.zero : diff;
  }

  double get qiblaBearingDegrees =>
      LocationZoneService.calculateQiblaBearing(latitude, longitude);

  double get distanceToKaabahKm =>
      LocationZoneService.calculateDistanceToKaabahKm(latitude, longitude);

  String get activeZoneDisplayLabel {
    if (localityName != null && localityName!.trim().isNotEmpty) {
      return '${activeZone.code} • $localityName';
    }
    return '${activeZone.code} • ${activeZone.negeri}';
  }

  /// Inisialisasi penuh aplikasi: muat tetapan, zon JAKIM, cache tempatan,
  /// auto-GPS jika diaktifkan, dan sync harian terus daripada JAKIM.
  Future<void> initialize() async {
    isInitializing = true;
    notifyListeners();

    try {
      await _notificationService.initialize();
      allZones = await _locationService.loadAllZones();
      await _loadPreferences();

      _lastLoadedDateIso = MalaysiaTime.formatIsoDate(MalaysiaTime.now());
      await _loadFromCacheForCurrentMonth();
      isInitializing = false;
      notifyListeners();

      _startLiveClock();

      // Jika Auto-GPS aktif, cuba kesan zon semasa; jika gagal, terus sync zon sedia ada
      if (autoGpsEnabled) {
        final gpsOk = await detectLocationAndSync(silentOnError: true);
        if (!gpsOk) {
          await syncJakimDailyIfNeeded(force: false);
        }
      } else {
        await syncJakimDailyIfNeeded(force: false);
      }
    } catch (e) {
      errorMessage = 'Ralat permulaan: $e';
      isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCode = prefs.getString(_prefZoneCode) ?? 'WLY01';
    final matched = await _locationService.findZoneByCode(savedCode);
    if (matched != null) {
      activeZone = matched;
    }

    autoGpsEnabled = prefs.getBool(_prefAutoGps) ?? true;
    localityName = prefs.getString(_prefLocality);
    latitude = prefs.getDouble(_prefLat) ?? 3.1390;
    longitude = prefs.getDouble(_prefLng) ?? 101.6869;
    resolutionMethod =
        prefs.getString(_prefResolutionMethod) ?? 'Zon Rasmi JAKIM';

    final modes = <AlertSlot, AlertSoundMode>{};
    for (final slot in AlertSlot.values) {
      final raw = prefs.getString(slot.prefKey);
      modes[slot] = AlertSoundMode.values.firstWhere(
        (m) => m.name == raw,
        orElse: () => slot.defaultMode,
      );
    }
    final savedVoice = prefs.getString(_prefAzanVoice);
    final selectedVoice = AzanVoice.values.firstWhere(
      (v) => v.name == savedVoice,
      orElse: () => AzanVoice.makkah,
    );
    notificationSettings = NotificationSettings(
      modes: modes,
      sahurLeadMinutes: prefs.getInt(_prefSahurLead) ?? 30,
      selectedAzanVoice: selectedVoice,
      useDedicatedSubuhAzan: prefs.getBool(_prefDedicatedSubuh) ?? true,
      respectPhoneSilentMode: prefs.getBool(_prefRespectSilent) ?? true,
      enableVibration: prefs.getBool(_prefEnableVibration) ?? true,
      azanVolume: (prefs.getDouble(_prefAzanVolume) ?? 0.85).clamp(0.0, 1.0),
      notificationVolume:
          (prefs.getDouble(_prefNotifVolume) ?? 0.75).clamp(0.0, 1.0),
      preReminderMinutes: prefs.getInt(_prefPreReminder) ?? 0,
      compactNotificationText: prefs.getBool(_prefCompactText) ?? false,
    );

    deviceAudioState = await AudioControlService.getAudioState();

    widgetMode = HomeWidgetMode.fromKey(prefs.getString(_prefWidgetMode));
    widgetColorPreset =
        HomeWidgetColorPreset.fromKey(prefs.getString(_prefWidgetColor));

    favoriteDoaIds = (prefs.getStringList(_prefFavoriteDuas) ?? []).toSet();
    arabicFontSize = prefs.getDouble(_prefArabicFontSize) ?? 24.0;
  }

  void _startLiveClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final nowMyt = MalaysiaTime.now();
      currentMyt = nowMyt;
      final todayIso = MalaysiaTime.formatIsoDate(nowMyt);

      // Kesan pertukaran hari (selepas 12:00 tengah malam MYT) secara automatik!
      if (todayIso != _lastLoadedDateIso) {
        _lastLoadedDateIso = todayIso;
        unawaited(_onDayRolledOver());
      }
      notifyListeners();
    });
  }

  Future<void> _onDayRolledOver() async {
    await _loadFromCacheForCurrentMonth();
    await syncJakimDailyIfNeeded(force: true);
  }

  /// Kesan lokasi GPS semasa, petakan ke Zon Rasmi JAKIM, dan tarik jadual terkini.
  Future<bool> detectLocationAndSync({bool silentOnError = false}) async {
    isDetectingGps = true;
    if (!silentOnError) errorMessage = null;
    notifyListeners();

    try {
      final detected = await _locationService.detectCurrentJakimZone();
      final zoneChanged = detected.zone.code != activeZone.code;

      activeZone = detected.zone;
      latitude = detected.latitude;
      longitude = detected.longitude;
      localityName = detected.localityName;
      resolutionMethod = detected.resolutionMethod;
      autoGpsEnabled = true;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefZoneCode, activeZone.code);
      await prefs.setBool(_prefAutoGps, true);
      if (localityName != null) {
        await prefs.setString(_prefLocality, localityName!);
      }
      await prefs.setDouble(_prefLat, latitude);
      await prefs.setDouble(_prefLng, longitude);
      await prefs.setString(_prefResolutionMethod, resolutionMethod);

      statusBanner = zoneChanged
          ? 'Zon dikemas kini ke ${activeZone.code} (${localityName ?? activeZone.negeri})'
          : 'Lokasi GPS disahkan: ${activeZone.code}';

      isDetectingGps = false;
      notifyListeners();

      await _loadFromCacheForCurrentMonth();
      await syncJakimDailyIfNeeded(force: zoneChanged);
      return true;
    } catch (e) {
      isDetectingGps = false;
      if (!silentOnError) {
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      }
      notifyListeners();
      return false;
    }
  }

  /// Tukar zon JAKIM secara manual (matikan auto-GPS sehingga pengguna aktifkan semula).
  Future<void> selectZoneManually(JakimZone zone) async {
    activeZone = zone;
    autoGpsEnabled = false;
    localityName = zone.daerah.split(',').first.trim();
    resolutionMethod = 'Pilihan Manual Zon JAKIM';
    errorMessage = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefZoneCode, zone.code);
    await prefs.setBool(_prefAutoGps, false);
    await prefs.setString(_prefLocality, localityName ?? zone.negeri);
    await prefs.setString(_prefResolutionMethod, resolutionMethod);

    notifyListeners();
    await _loadFromCacheForCurrentMonth();
    await syncJakimDailyIfNeeded(force: true);
  }

  /// Sync data terkini setiap hari terus daripada JAKIM e-Solat.
  ///
  /// Jika [force] == false, semak dahulu sama ada hari ini sudah disegerakkan
  /// dalam SQLite. Jika belum (atau hari baru), tarik data bulan semasa &
  /// pra-muat bulan hadapan jika menghampiri hujung bulan.
  Future<void> syncJakimDailyIfNeeded({bool force = false}) async {
    final nowMyt = MalaysiaTime.now();
    final todayIso = MalaysiaTime.formatIsoDate(nowMyt);
    final ym = '${nowMyt.year}-${nowMyt.month.toString().padLeft(2, '0')}';

    if (!force) {
      final alreadySynced = await _cacheDb.isSyncedToday(
        activeZone.code,
        ym,
        todayIso,
      );
      if (alreadySynced && todayPrayer != null) {
        await _rescheduleNotifications();
        return;
      }
    }

    isSyncing = true;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _apiService.fetchMonthlyPrayerTimes(
        zone: activeZone.code,
        year: nowMyt.year,
        month: nowMyt.month,
      );

      if (result.days.isNotEmpty) {
        await _cacheDb.upsertMonthlyTimes(
          zone: activeZone.code,
          yearMonth: ym,
          days: result.days,
          syncedDateIso: todayIso,
          syncedAt: result.syncedAt,
          source: result.source,
        );
        lastSyncedAt = result.syncedAt;
        dataSourceLabel = result.source;
      }

      // Pra-muat bulan hadapan pada 4 hari terakhir bulan semasa supaya
      // notifikasi Azan & waktu Imsak esok pada hujung bulan tidak terputus.
      final daysInMonth = DateTime(nowMyt.year, nowMyt.month + 1, 0).day;
      if (nowMyt.day >= daysInMonth - 3) {
        final nextMonthDate = DateTime(nowMyt.year, nowMyt.month + 1, 1);
        unawaited(
          ensureMonthCached(nextMonthDate.year, nextMonthDate.month),
        );
      }

      await _loadFromCacheForCurrentMonth();
      await _rescheduleNotifications();
      statusBanner =
          'Disegerakkan dengan ${result.source} (${MalaysiaTime.formatTime12h(result.syncedAt)})';
    } catch (e) {
      if (todayPrayer == null) {
        errorMessage =
            'Tidak dapat mencapai pelayan JAKIM buat masa ini. Semak sambungan internet anda.';
      } else {
        statusBanner =
            'Mod offline — memaparkan jadual rasmi JAKIM yang tersimpan.';
      }
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  /// Muatkan jadual JAKIM bagi bulan tertentu (digunakan oleh Kalendar Hijri).
  Future<List<DailyPrayerTime>> ensureMonthCached(int year, int month) async {
    final ym = '$year-${month.toString().padLeft(2, '0')}';
    final cached = await _cacheDb.getMonthPrayerTimes(activeZone.code, ym);
    if (cached.length >= 28) {
      for (final d in cached) {
        cachedDaysByIso[d.dateIso] = d;
      }
      notifyListeners();
      return cached;
    }

    try {
      final result = await _apiService.fetchMonthlyPrayerTimes(
        zone: activeZone.code,
        year: year,
        month: month,
      );
      if (result.days.isNotEmpty) {
        final todayIso = MalaysiaTime.formatIsoDate(MalaysiaTime.now());
        await _cacheDb.upsertMonthlyTimes(
          zone: activeZone.code,
          yearMonth: ym,
          days: result.days,
          syncedDateIso: todayIso,
          syncedAt: result.syncedAt,
          source: result.source,
        );
        for (final d in result.days) {
          cachedDaysByIso[d.dateIso] = d;
        }
        notifyListeners();
        return result.days;
      }
    } catch (_) {
      // Pulangkan apa sahaja yang ada dalam cache
    }
    return cached;
  }

  Future<void> _loadFromCacheForCurrentMonth() async {
    final nowMyt = MalaysiaTime.now();
    final todayIso = MalaysiaTime.formatIsoDate(nowMyt);
    final tomorrowIso =
        MalaysiaTime.formatIsoDate(nowMyt.add(const Duration(days: 1)));
    final ym = '${nowMyt.year}-${nowMyt.month.toString().padLeft(2, '0')}';

    final monthDays = await _cacheDb.getMonthPrayerTimes(activeZone.code, ym);
    cachedDaysByIso = {
      for (final d in monthDays) d.dateIso: d,
    };

    todayPrayer =
        cachedDaysByIso[todayIso] ?? await _cacheDb.getPrayerTime(activeZone.code, todayIso);
    tomorrowPrayer = cachedDaysByIso[tomorrowIso] ??
        await _cacheDb.getPrayerTime(activeZone.code, tomorrowIso);

    final meta = await _cacheDb.getSyncMeta(activeZone.code, ym);
    if (meta != null) {
      lastSyncedAt = DateTime.tryParse(meta['last_synced_at'] as String? ?? '');
      dataSourceLabel =
          (meta['source'] as String?) ?? 'JAKIM e-Solat (Rasmi)';
    }

    if (todayPrayer != null) {
      unawaited(
        HomeWidgetService.syncHomeWidgets(
          today: todayPrayer!,
          tomorrow: tomorrowPrayer,
          zoneDisplayLabel: activeZoneDisplayLabel,
          zoneCode: activeZone.code,
          zoneLocation: localityName ?? activeZone.negeri,
          nowMyt: nowMyt,
          fasting: fastingInfo,
          qiblaBearingDegrees: qiblaBearingDegrees,
          mode: widgetMode,
          colorPreset: widgetColorPreset,
        ),
      );
    }

    notifyListeners();
  }

  Future<void> _rescheduleNotifications() async {
    try {
      final todayIso = MalaysiaTime.formatIsoDate(MalaysiaTime.now());
      final upcoming = await _cacheDb.getUpcomingPrayerTimes(
        activeZone.code,
        todayIso,
        limit: 8,
      );
      if (upcoming.isEmpty) return;

      scheduledNotificationsCount =
          await _notificationService.rescheduleUpcoming(
        upcomingDays: upcoming,
        settings: notificationSettings,
        zoneDisplayLabel: activeZoneDisplayLabel,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Amaran penjadualan notifikasi: $e');
    }
  }

  Future<void> updateAlertMode(AlertSlot slot, AlertSoundMode mode) async {
    final updated = Map<AlertSlot, AlertSoundMode>.from(
      notificationSettings.modes,
    );
    updated[slot] = mode;
    notificationSettings = notificationSettings.copyWith(modes: updated);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(slot.prefKey, mode.name);
    await _rescheduleNotifications();
  }

  Future<void> updateSahurLeadMinutes(int minutes) async {
    notificationSettings =
        notificationSettings.copyWith(sahurLeadMinutes: minutes);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefSahurLead, minutes);
    await _rescheduleNotifications();
  }

  Future<void> updateAzanVoice(AzanVoice voice) async {
    notificationSettings =
        notificationSettings.copyWith(selectedAzanVoice: voice);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefAzanVoice, voice.name);
    await _rescheduleNotifications();
  }

  Future<void> updateDedicatedSubuhAzan(bool enabled) async {
    notificationSettings =
        notificationSettings.copyWith(useDedicatedSubuhAzan: enabled);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefDedicatedSubuh, enabled);
    await _rescheduleNotifications();
  }

  Future<void> refreshDeviceAudioState() async {
    deviceAudioState = await AudioControlService.getAudioState();
    notifyListeners();
  }

  Future<void> updateRespectPhoneSilentMode(bool enabled) async {
    notificationSettings =
        notificationSettings.copyWith(respectPhoneSilentMode: enabled);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefRespectSilent, enabled);
    await _rescheduleNotifications();
  }

  Future<void> updateEnableVibration(bool enabled) async {
    notificationSettings =
        notificationSettings.copyWith(enableVibration: enabled);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnableVibration, enabled);
    await _rescheduleNotifications();
  }

  Future<void> updateAzanVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    notificationSettings = notificationSettings.copyWith(azanVolume: clamped);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefAzanVolume, clamped);
    await AudioControlService.setAzanVolume(
      clamped,
      respectSilentMode: notificationSettings.respectPhoneSilentMode,
    );
  }

  Future<void> updateNotificationVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    notificationSettings =
        notificationSettings.copyWith(notificationVolume: clamped);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefNotifVolume, clamped);
    await AudioControlService.setNotificationVolume(clamped);
  }

  Future<void> updatePreReminderMinutes(int minutes) async {
    notificationSettings =
        notificationSettings.copyWith(preReminderMinutes: minutes);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefPreReminder, minutes);
    await _rescheduleNotifications();
  }

  Future<void> updateCompactNotificationText(bool compact) async {
    notificationSettings =
        notificationSettings.copyWith(compactNotificationText: compact);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefCompactText, compact);
    await _rescheduleNotifications();
  }

  Future<PhoneRingerMode> sendTestNotification() async {
    final mode = await _notificationService.sendTestNotification(
      zoneLabel: activeZoneDisplayLabel,
      settings: notificationSettings,
    );
    await refreshDeviceAudioState();
    return mode;
  }

  Future<void> updateWidgetMode(HomeWidgetMode mode) async {
    widgetMode = mode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefWidgetMode, mode.key);
    await HomeWidgetService.setWidgetStyle(
      mode: widgetMode,
      colorPreset: widgetColorPreset,
    );
    if (todayPrayer != null) {
      unawaited(
        HomeWidgetService.syncHomeWidgets(
          today: todayPrayer!,
          tomorrow: tomorrowPrayer,
          zoneDisplayLabel: activeZoneDisplayLabel,
          zoneCode: activeZone.code,
          zoneLocation: localityName ?? activeZone.negeri,
          nowMyt: MalaysiaTime.now(),
          fasting: fastingInfo,
          qiblaBearingDegrees: qiblaBearingDegrees,
          mode: widgetMode,
          colorPreset: widgetColorPreset,
        ),
      );
    }
  }

  Future<void> updateWidgetColorPreset(HomeWidgetColorPreset preset) async {
    widgetColorPreset = preset;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefWidgetColor, preset.key);
    await HomeWidgetService.setWidgetStyle(
      mode: widgetMode,
      colorPreset: widgetColorPreset,
    );
    if (todayPrayer != null) {
      unawaited(
        HomeWidgetService.syncHomeWidgets(
          today: todayPrayer!,
          tomorrow: tomorrowPrayer,
          zoneDisplayLabel: activeZoneDisplayLabel,
          zoneCode: activeZone.code,
          zoneLocation: localityName ?? activeZone.negeri,
          nowMyt: MalaysiaTime.now(),
          fasting: fastingInfo,
          qiblaBearingDegrees: qiblaBearingDegrees,
          mode: widgetMode,
          colorPreset: widgetColorPreset,
        ),
      );
    }
  }

  Future<void> toggleFavoriteDoa(String doaId) async {
    if (favoriteDoaIds.contains(doaId)) {
      favoriteDoaIds.remove(doaId);
    } else {
      favoriteDoaIds.add(doaId);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefFavoriteDuas, favoriteDoaIds.toList());
  }

  Future<void> updateArabicFontSize(double size) async {
    arabicFontSize = size.clamp(18.0, 34.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefArabicFontSize, arabicFontSize);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _apiService.dispose();
    super.dispose();
  }
}
