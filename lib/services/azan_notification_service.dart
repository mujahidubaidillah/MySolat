import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';

/// Pilihan audio Azan tersuai yang dibundel dalam `android/app/src/main/res/raw/`
/// dan bundle iOS (`ios/Runner/*.caf`).
enum AzanVoice {
  makkah,
  madinah,
  subuh,
}

extension AzanVoiceMeta on AzanVoice {
  String get title {
    switch (this) {
      case AzanVoice.makkah:
        return 'Azan Makkah';
      case AzanVoice.madinah:
        return 'Azan Madinah';
      case AzanVoice.subuh:
        return 'Azan Subuh (Makkah)';
    }
  }

  String get subtitle {
    switch (this) {
      case AzanVoice.makkah:
        return 'Masjidil Haram, Makkah al-Mukarramah';
      case AzanVoice.madinah:
        return 'Masjid Nabawi, Madinah al-Munawwarah';
      case AzanVoice.subuh:
        return 'Bacaan khas Subuh (As-salatu khairum minan-naum)';
    }
  }

  /// Nama fail dalam `android/app/src/main/res/raw/` (tanpa sambungan .mp3).
  String get androidRawResource {
    switch (this) {
      case AzanVoice.makkah:
        return 'azan_makkah';
      case AzanVoice.madinah:
        return 'azan_madinah';
      case AzanVoice.subuh:
        return 'azan_subuh';
    }
  }

  /// Nama fail audio dalam bundle iOS (`ios/Runner/`).
  String get iosSoundFile => '$androidRawResource.caf';

  /// Laluan aset pratonton dalam aplikasi (`assets/audio/`).
  String get previewAssetPath => 'audio/$androidRawResource.mp3';

  /// ID saluran Android unik bagi setiap bunyi (wajib pada Android 8+).
  String get androidChannelId => 'noorsolat_${androidRawResource}_v1';
}

enum AlertSoundMode {
  azan,
  ringkas,
  senyap,
}

extension AlertSoundModeMeta on AlertSoundMode {
  String get label {
    switch (this) {
      case AlertSoundMode.azan:
        return 'Azan Penuh';
      case AlertSoundMode.ringkas:
        return 'Nada Ringkas';
      case AlertSoundMode.senyap:
        return 'Senyap / Mati';
    }
  }
}

/// Kunci notifikasi untuk 5 waktu solat fardhu, Syuruk, Imsak dan Sahur.
enum AlertSlot {
  sahur,
  imsak,
  fajr,
  syuruk,
  dhuhr,
  asr,
  maghrib,
  isha,
}

extension AlertSlotMeta on AlertSlot {
  String get label {
    switch (this) {
      case AlertSlot.sahur:
        return 'Peringatan Sahur';
      case AlertSlot.imsak:
        return 'Waktu Imsak (Puasa)';
      case AlertSlot.fajr:
        return 'Azan Subuh (Mula Puasa)';
      case AlertSlot.syuruk:
        return 'Waktu Syuruk';
      case AlertSlot.dhuhr:
        return 'Azan Zohor';
      case AlertSlot.asr:
        return 'Azan Asar';
      case AlertSlot.maghrib:
        return 'Azan Maghrib (Berbuka Puasa)';
      case AlertSlot.isha:
        return 'Azan Isyak';
    }
  }

  String get prefKey => 'alert_mode_$name';

  AlertSoundMode get defaultMode {
    switch (this) {
      case AlertSlot.fajr:
      case AlertSlot.dhuhr:
      case AlertSlot.asr:
      case AlertSlot.maghrib:
      case AlertSlot.isha:
        return AlertSoundMode.azan;
      case AlertSlot.imsak:
      case AlertSlot.sahur:
        return AlertSoundMode.ringkas;
      case AlertSlot.syuruk:
        return AlertSoundMode.senyap;
    }
  }
}

class NotificationSettings {
  final Map<AlertSlot, AlertSoundMode> modes;
  final int sahurLeadMinutes;
  final AzanVoice selectedAzanVoice;
  final bool useDedicatedSubuhAzan;

  const NotificationSettings({
    required this.modes,
    this.sahurLeadMinutes = 30,
    this.selectedAzanVoice = AzanVoice.makkah,
    this.useDedicatedSubuhAzan = true,
  });

  factory NotificationSettings.defaults() {
    return NotificationSettings(
      modes: {
        for (final slot in AlertSlot.values) slot: slot.defaultMode,
      },
      sahurLeadMinutes: 30,
      selectedAzanVoice: AzanVoice.makkah,
      useDedicatedSubuhAzan: true,
    );
  }

  AlertSoundMode modeFor(AlertSlot slot) => modes[slot] ?? slot.defaultMode;

  /// Menentukan bunyi Azan yang tepat bagi sesuatu [slot].
  /// Subuh secara automatik menggunakan `azan_subuh` apabila [useDedicatedSubuhAzan] aktif.
  AzanVoice voiceForSlot(AlertSlot slot) {
    if (slot == AlertSlot.fajr && useDedicatedSubuhAzan) {
      return AzanVoice.subuh;
    }
    return selectedAzanVoice;
  }

  NotificationSettings copyWith({
    Map<AlertSlot, AlertSoundMode>? modes,
    int? sahurLeadMinutes,
    AzanVoice? selectedAzanVoice,
    bool? useDedicatedSubuhAzan,
  }) {
    return NotificationSettings(
      modes: modes ?? Map<AlertSlot, AlertSoundMode>.from(this.modes),
      sahurLeadMinutes: sahurLeadMinutes ?? this.sahurLeadMinutes,
      selectedAzanVoice: selectedAzanVoice ?? this.selectedAzanVoice,
      useDedicatedSubuhAzan:
          useDedicatedSubuhAzan ?? this.useDedicatedSubuhAzan,
    );
  }
}

/// Servis penjadualan notifikasi Azan tersuai (Makkah, Madinah, Subuh & Ringkas)
/// dan waktu penting Puasa dalam zon masa rasmi `Asia/Kuala_Lumpur`.
class AzanNotificationService {
  static const String _ringkasChannelId = 'noorsolat_azan_ringkas_v1';
  static const String _ringkasRawResource = 'azan_ringkas';
  static const String _ringkasIosSound = 'azan_ringkas.caf';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  late tz.Location _klLocation;

  AzanNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    _klLocation = tz.getLocation('Asia/Kuala_Lumpur');
    tz.setLocalLocation(_klLocation);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    try {
      await _plugin.initialize(settings);
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();
      await _registerAndroidChannels(androidPlugin);
      _initialized = true;
    } catch (e) {
      debugPrint('Amaran inisialisasi notifikasi (mungkin persekitaran ujian): $e');
    }
  }

  /// Mendaftarkan saluran notifikasi Android 8+ khusus bagi setiap fail audio Azan.
  Future<void> _registerAndroidChannels(
    AndroidFlutterLocalNotificationsPlugin? androidPlugin,
  ) async {
    if (androidPlugin == null) return;

    for (final voice in AzanVoice.values) {
      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          voice.androidChannelId,
          voice.title,
          description: 'Notifikasi waktu solat rasmi JAKIM (${voice.subtitle})',
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(voice.androidRawResource),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
        ),
      );
    }

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        _ringkasChannelId,
        'Nada Ringkas Solat & Puasa',
        description: 'Peringatan Takbir ringkas bagi Sahur, Imsak & Waktu Solat.',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(_ringkasRawResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
      ),
    );
  }

  /// Membina objek [NotificationDetails] dengan bunyi audio tersuai Android & iOS.
  static NotificationDetails buildNotificationDetails({
    required AlertSlot slot,
    required AlertSoundMode mode,
    required NotificationSettings settings,
  }) {
    if (mode == AlertSoundMode.ringkas) {
      return const NotificationDetails(
        android: AndroidNotificationDetails(
          _ringkasChannelId,
          'Nada Ringkas Solat & Puasa',
          channelDescription:
              'Peringatan Takbir ringkas bagi Sahur, Imsak & Waktu Solat.',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(_ringkasRawResource),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          sound: _ringkasIosSound,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      );
    }

    final voice = settings.voiceForSlot(slot);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        voice.androidChannelId,
        voice.title,
        channelDescription:
            'Notifikasi waktu solat rasmi JAKIM (${voice.subtitle})',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(voice.androidRawResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        category: AndroidNotificationCategory.alarm,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: voice.iosSoundFile,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  /// Menjadualkan semula semua notifikasi Azan & Puasa untuk sehingga 7 hari
  /// akan datang berdasarkan jadual rasmi JAKIM terkini dan kod zon semasa.
  Future<int> rescheduleUpcoming({
    required List<DailyPrayerTime> upcomingDays,
    required NotificationSettings settings,
    required String zoneDisplayLabel,
  }) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return 0;

    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Amaran cancelAll notifikasi: $e');
    }

    final nowMyt = MalaysiaTime.now();
    int scheduledCount = 0;
    int notifId = 1000;

    final daysToSchedule = upcomingDays.take(7).toList();

    for (final day in daysToSchedule) {
      final slotTimes = <AlertSlot, DateTime>{
        AlertSlot.sahur: day.imsak.subtract(
          Duration(minutes: settings.sahurLeadMinutes),
        ),
        AlertSlot.imsak: day.imsak,
        AlertSlot.fajr: day.fajr,
        AlertSlot.syuruk: day.syuruk,
        AlertSlot.dhuhr: day.dhuhr,
        AlertSlot.asr: day.asr,
        AlertSlot.maghrib: day.maghrib,
        AlertSlot.isha: day.isha,
      };

      for (final entry in slotTimes.entries) {
        final slot = entry.key;
        final timeMyt = entry.value;
        final mode = settings.modeFor(slot);

        if (mode == AlertSoundMode.senyap) continue;
        if (!timeMyt.isAfter(nowMyt)) continue;

        final scheduledTz = tz.TZDateTime(
          _klLocation,
          timeMyt.year,
          timeMyt.month,
          timeMyt.day,
          timeMyt.hour,
          timeMyt.minute,
          timeMyt.second,
        );

        final title = _buildTitle(slot, day.zone);
        final body = _buildBody(
          slot: slot,
          timeMyt: timeMyt,
          zoneLabel: zoneDisplayLabel,
          sahurLeadMinutes: settings.sahurLeadMinutes,
        );

        final details = buildNotificationDetails(
          slot: slot,
          mode: mode,
          settings: settings,
        );

        try {
          await _plugin.zonedSchedule(
            notifId++,
            title,
            body,
            scheduledTz,
            details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
          scheduledCount++;
        } catch (e) {
          debugPrint('Gagal jadual notifikasi $slot: $e');
        }
      }
    }

    return scheduledCount;
  }

  Future<void> sendTestNotification({
    required String zoneLabel,
    required NotificationSettings settings,
  }) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return;

    final voice = settings.selectedAzanVoice;
    final details = buildNotificationDetails(
      slot: AlertSlot.dhuhr,
      mode: AlertSoundMode.azan,
      settings: settings,
    );

    await _plugin.show(
      9999,
      'Ujian ${voice.title} • MySolat',
      'Notifikasi audio tersuai (${voice.title}) untuk zon $zoneLabel sedia berfungsi.',
      details,
    );
  }

  static String _buildTitle(AlertSlot slot, String zoneCode) {
    switch (slot) {
      case AlertSlot.sahur:
        return 'Peringatan Sahur • $zoneCode';
      case AlertSlot.imsak:
        return 'Waktu Imsak • $zoneCode';
      case AlertSlot.fajr:
        return 'Masuk Waktu Subuh (Mula Puasa) • $zoneCode';
      case AlertSlot.syuruk:
        return 'Waktu Syuruk • $zoneCode';
      case AlertSlot.dhuhr:
        return 'Masuk Waktu Zohor • $zoneCode';
      case AlertSlot.asr:
        return 'Masuk Waktu Asar • $zoneCode';
      case AlertSlot.maghrib:
        return 'Waktu Maghrib & Berbuka Puasa • $zoneCode';
      case AlertSlot.isha:
        return 'Masuk Waktu Isyak • $zoneCode';
    }
  }

  static String _buildBody({
    required AlertSlot slot,
    required DateTime timeMyt,
    required String zoneLabel,
    required int sahurLeadMinutes,
  }) {
    final t = MalaysiaTime.formatTime12h(timeMyt);
    switch (slot) {
      case AlertSlot.sahur:
        return 'Tinggal $sahurLeadMinutes minit lagi sebelum waktu Imsak ($zoneLabel). Jangan lupa niat puasa.';
      case AlertSlot.imsak:
        return 'Waktu Imsak telah masuk pada $t ($zoneLabel). 10 minit lagi sebelum Subuh.';
      case AlertSlot.fajr:
        return 'Allahuakbar! Telah masuk waktu Subuh ($t) bagi $zoneLabel. Waktu mula berpuasa.';
      case AlertSlot.syuruk:
        return 'Matahari terbit (Syuruk) pada $t bagi $zoneLabel.';
      case AlertSlot.dhuhr:
        return 'Telah masuk waktu Solat Fardhu Zohor ($t) bagi $zoneLabel.';
      case AlertSlot.asr:
        return 'Telah masuk waktu Solat Fardhu Asar ($t) bagi $zoneLabel.';
      case AlertSlot.maghrib:
        return 'Selamat Berbuka Puasa! Telah masuk waktu Maghrib ($t) bagi $zoneLabel.';
      case AlertSlot.isha:
        return 'Telah masuk waktu Solat Fardhu Isyak ($t) bagi $zoneLabel.';
    }
  }
}
