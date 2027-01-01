import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';
import 'audio_control_service.dart';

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

  /// ID saluran Android unik mengikut suara dan mod aliran bunyi (Ikut Mod Telefon vs Penggera).
  String androidChannelId({required bool respectPhoneSilentMode}) {
    final streamTag = respectPhoneSilentMode ? 'notif' : 'alarm';
    return 'mysolat_${androidRawResource}_${streamTag}_v2';
  }
}

enum AlertSoundMode {
  azan,
  ringkas,
  getar,
  senyap,
}

extension AlertSoundModeMeta on AlertSoundMode {
  String get label {
    switch (this) {
      case AlertSoundMode.azan:
        return 'Azan Penuh';
      case AlertSoundMode.ringkas:
        return 'Nada Ringkas';
      case AlertSoundMode.getar:
        return 'Getar Sahaja';
      case AlertSoundMode.senyap:
        return 'Mati / Senyap';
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

  String get shortName {
    switch (this) {
      case AlertSlot.sahur:
        return 'Sahur';
      case AlertSlot.imsak:
        return 'Imsak';
      case AlertSlot.fajr:
        return 'Subuh';
      case AlertSlot.syuruk:
        return 'Syuruk';
      case AlertSlot.dhuhr:
        return 'Zohor';
      case AlertSlot.asr:
        return 'Asar';
      case AlertSlot.maghrib:
        return 'Maghrib';
      case AlertSlot.isha:
        return 'Isyak';
    }
  }

  bool get isFardhuSlot =>
      this == AlertSlot.fajr ||
      this == AlertSlot.dhuhr ||
      this == AlertSlot.asr ||
      this == AlertSlot.maghrib ||
      this == AlertSlot.isha;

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

  /// Jika true (lalai): Azan & notifikasi menggunakan aliran `notification`
  /// supaya apabila telefon dalam mod Silent/Vibrate, tiada bunyi keluar dan
  /// hanya bergetar mengikut tetapan pengguna telefon.
  final bool respectPhoneSilentMode;

  /// Kawalan getaran (vibrate) notifikasi.
  final bool enableVibration;

  /// Kelantangan audio Azan (0.0 .. 1.0).
  final double azanVolume;

  /// Kelantangan notifikasi (0.0 .. 1.0).
  final double notificationVolume;

  /// Peringatan awal sebelum masuk waktu solat fardhu (0 = mati, atau 5/10/15 minit).
  final int preReminderMinutes;

  /// Gaya teks notifikasi: false = Lengkap, true = Ringkas.
  final bool compactNotificationText;

  const NotificationSettings({
    required this.modes,
    this.sahurLeadMinutes = 30,
    this.selectedAzanVoice = AzanVoice.makkah,
    this.useDedicatedSubuhAzan = true,
    this.respectPhoneSilentMode = true,
    this.enableVibration = true,
    this.azanVolume = 0.85,
    this.notificationVolume = 0.75,
    this.preReminderMinutes = 0,
    this.compactNotificationText = false,
  });

  factory NotificationSettings.defaults() {
    return NotificationSettings(
      modes: {
        for (final slot in AlertSlot.values) slot: slot.defaultMode,
      },
      sahurLeadMinutes: 30,
      selectedAzanVoice: AzanVoice.makkah,
      useDedicatedSubuhAzan: true,
      respectPhoneSilentMode: true,
      enableVibration: true,
      azanVolume: 0.85,
      notificationVolume: 0.75,
      preReminderMinutes: 0,
      compactNotificationText: false,
    );
  }

  AlertSoundMode modeFor(AlertSlot slot) => modes[slot] ?? slot.defaultMode;

  /// Menentukan bunyi Azan yang tepat bagi sesuatu [slot].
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
    bool? respectPhoneSilentMode,
    bool? enableVibration,
    double? azanVolume,
    double? notificationVolume,
    int? preReminderMinutes,
    bool? compactNotificationText,
  }) {
    return NotificationSettings(
      modes: modes ?? Map<AlertSlot, AlertSoundMode>.from(this.modes),
      sahurLeadMinutes: sahurLeadMinutes ?? this.sahurLeadMinutes,
      selectedAzanVoice: selectedAzanVoice ?? this.selectedAzanVoice,
      useDedicatedSubuhAzan:
          useDedicatedSubuhAzan ?? this.useDedicatedSubuhAzan,
      respectPhoneSilentMode:
          respectPhoneSilentMode ?? this.respectPhoneSilentMode,
      enableVibration: enableVibration ?? this.enableVibration,
      azanVolume: azanVolume ?? this.azanVolume,
      notificationVolume: notificationVolume ?? this.notificationVolume,
      preReminderMinutes: preReminderMinutes ?? this.preReminderMinutes,
      compactNotificationText:
          compactNotificationText ?? this.compactNotificationText,
    );
  }
}

/// Servis penjadualan notifikasi Azan tersuai (Makkah, Madinah, Subuh & Ringkas),
/// mod getar sahaja, peringatan awal, dan pematuhan mod Silent/Vibrate telefon
/// dalam zon masa rasmi `Asia/Kuala_Lumpur`.
class AzanNotificationService {
  static const String _ringkasNotifChannelId = 'mysolat_ringkas_notif_v2';
  static const String _ringkasAlarmChannelId = 'mysolat_ringkas_alarm_v2';
  static const String _vibrateOnlyChannelId = 'mysolat_vibrate_only_v2';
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

  /// Mendaftarkan saluran notifikasi Android 8+ khusus bagi setiap suara Azan
  /// (aliran `notification` yang patuh mod Silent/Vibrate telefon + aliran `alarm` pilihan).
  Future<void> _registerAndroidChannels(
    AndroidFlutterLocalNotificationsPlugin? androidPlugin,
  ) async {
    if (androidPlugin == null) return;

    for (final voice in AzanVoice.values) {
      // 1. Aliran Notifikasi (Ikut Mod Telefon — senyap/getar bila telefon Silent/Vibrate)
      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          voice.androidChannelId(respectPhoneSilentMode: true),
          '${voice.title} (Ikut Mod Telefon)',
          description:
              'Azan mengikut tetapan bunyi/getar/senyap telefon (${voice.subtitle})',
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(voice.androidRawResource),
          audioAttributesUsage: AudioAttributesUsage.notification,
          enableVibration: true,
        ),
      );

      // 2. Aliran Penggera (Opsyenal — tetap berbunyi walaupun telefon senyap)
      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          voice.androidChannelId(respectPhoneSilentMode: false),
          '${voice.title} (Penggera)',
          description:
              'Azan penggera penuh walaupun telefon dalam mod senyap (${voice.subtitle})',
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
        _ringkasNotifChannelId,
        'Nada Ringkas Solat & Puasa (Ikut Mod Telefon)',
        description:
            'Peringatan Takbir ringkas mengikut mod bunyi/getar telefon.',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(_ringkasRawResource),
        audioAttributesUsage: AudioAttributesUsage.notification,
        enableVibration: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        _ringkasAlarmChannelId,
        'Nada Ringkas Solat & Puasa (Penggera)',
        description: 'Peringatan Takbir ringkas melalui saluran penggera.',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(_ringkasRawResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        _vibrateOnlyChannelId,
        'Notifikasi Getar Sahaja',
        description: 'Peringatan waktu solat dengan getaran tanpa bunyi.',
        importance: Importance.high,
        playSound: false,
        enableVibration: true,
      ),
    );
  }

  /// Membina objek [NotificationDetails] yang menghormati mod Silent/Vibrate telefon,
  /// mod Getar Sahaja, dan bunyi audio Azan tersuai Android & iOS.
  static NotificationDetails buildNotificationDetails({
    required AlertSlot slot,
    required AlertSoundMode mode,
    required NotificationSettings settings,
  }) {
    final respectSilent = settings.respectPhoneSilentMode;
    final audioUsage = respectSilent
        ? AudioAttributesUsage.notification
        : AudioAttributesUsage.alarm;
    final androidCategory = respectSilent
        ? AndroidNotificationCategory.reminder
        : AndroidNotificationCategory.alarm;

    // Mod Getar Sahaja (tiada bunyi, hanya getar)
    if (mode == AlertSoundMode.getar) {
      return NotificationDetails(
        android: AndroidNotificationDetails(
          _vibrateOnlyChannelId,
          'Notifikasi Getar Sahaja',
          channelDescription: 'Peringatan waktu solat dengan getaran tanpa bunyi.',
          importance: Importance.high,
          priority: Priority.high,
          playSound: false,
          enableVibration: settings.enableVibration,
          category: AndroidNotificationCategory.reminder,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: false,
        ),
      );
    }

    // Mod Nada Ringkas (Takbir 8 saat)
    if (mode == AlertSoundMode.ringkas) {
      return NotificationDetails(
        android: AndroidNotificationDetails(
          respectSilent ? _ringkasNotifChannelId : _ringkasAlarmChannelId,
          respectSilent
              ? 'Nada Ringkas Solat & Puasa (Ikut Mod Telefon)'
              : 'Nada Ringkas Solat & Puasa (Penggera)',
          channelDescription:
              'Peringatan Takbir ringkas bagi Sahur, Imsak & Waktu Solat.',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          sound: const RawResourceAndroidNotificationSound(_ringkasRawResource),
          audioAttributesUsage: audioUsage,
          enableVibration: settings.enableVibration,
          category: androidCategory,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          sound: _ringkasIosSound,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      );
    }

    // Mod Azan Penuh (Makkah / Madinah / Subuh Khas)
    final voice = settings.voiceForSlot(slot);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        voice.androidChannelId(respectPhoneSilentMode: respectSilent),
        respectSilent
            ? '${voice.title} (Ikut Mod Telefon)'
            : '${voice.title} (Penggera)',
        channelDescription:
            'Notifikasi waktu solat rasmi JAKIM (${voice.subtitle})',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(voice.androidRawResource),
        audioAttributesUsage: audioUsage,
        enableVibration: settings.enableVibration,
        category: androidCategory,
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

  /// Menjadualkan semula semua notifikasi Azan, Peringatan Awal & Puasa
  /// untuk sehingga 7 hari akan datang berdasarkan jadual rasmi JAKIM terkini.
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

    // Jika peringatan awal aktif, hadkan kepada 5 hari supaya sentiasa bawah 64 notifikasi iOS
    final maxDays = settings.preReminderMinutes > 0 ? 5 : 7;
    final daysToSchedule = upcomingDays.take(maxDays).toList();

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

        // 1. Peringatan Awal Sebelum Masuk Waktu Solat Fardhu (jika diaktifkan)
        if (settings.preReminderMinutes > 0 && slot.isFardhuSlot) {
          final preTime = timeMyt.subtract(
            Duration(minutes: settings.preReminderMinutes),
          );
          if (preTime.isAfter(nowMyt)) {
            final preTz = tz.TZDateTime(
              _klLocation,
              preTime.year,
              preTime.month,
              preTime.day,
              preTime.hour,
              preTime.minute,
              preTime.second,
            );
            final preMode = mode == AlertSoundMode.getar
                ? AlertSoundMode.getar
                : AlertSoundMode.ringkas;
            final preDetails = buildNotificationDetails(
              slot: slot,
              mode: preMode,
              settings: settings,
            );
            try {
              await _plugin.zonedSchedule(
                notifId++,
                '${settings.preReminderMinutes} minit lagi masuk ${slot.shortName} • ${day.zone}',
                settings.compactNotificationText
                    ? '${slot.shortName} pada ${MalaysiaTime.formatTime12h(timeMyt)} (${day.zone})'
                    : 'Bersedia untuk solat ${slot.shortName} pada ${MalaysiaTime.formatTime12h(timeMyt)} bagi $zoneDisplayLabel.',
                preTz,
                preDetails,
                androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
                uiLocalNotificationDateInterpretation:
                    UILocalNotificationDateInterpretation.absoluteTime,
              );
              scheduledCount++;
            } catch (e) {
              debugPrint('Gagal jadual peringatan awal $slot: $e');
            }
          }
        }

        // 2. Notifikasi Tepat Masuk Waktu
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

        final title = _buildTitle(
          slot,
          day.zone,
          compact: settings.compactNotificationText,
        );
        final body = _buildBody(
          slot: slot,
          timeMyt: timeMyt,
          zoneLabel: zoneDisplayLabel,
          sahurLeadMinutes: settings.sahurLeadMinutes,
          compact: settings.compactNotificationText,
        );

        final details = buildNotificationDetails(
          slot: slot,
          mode: mode,
          settings: settings,
        );

        final id = notifId++;
        try {
          await _plugin.zonedSchedule(
            id,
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
          // Jika kebenaran "Penggera & peringatan" (exact alarm) ditolak,
          // jadualkan secara anggaran supaya azan tetap berbunyi.
          debugPrint('Exact alarm gagal untuk $slot, guna mod anggaran: $e');
          try {
            await _plugin.zonedSchedule(
              id,
              title,
              body,
              scheduledTz,
              details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
            scheduledCount++;
          } catch (e2) {
            debugPrint('Gagal jadual notifikasi $slot: $e2');
          }
        }
      }
    }

    return scheduledCount;
  }

  /// Menguji notifikasi dengan mematuhi mod Silent/Vibrate telefon apabila
  /// [settings.respectPhoneSilentMode] aktif.
  Future<PhoneRingerMode> sendTestNotification({
    required String zoneLabel,
    required NotificationSettings settings,
  }) async {
    if (!_initialized) {
      await initialize();
    }
    final audioState = await AudioControlService.getAudioState();
    if (!_initialized) return audioState.ringerMode;

    final silentOverrideToVibrate = settings.respectPhoneSilentMode &&
        audioState.ringerMode.isSilentOrVibrate;

    final effectiveMode =
        silentOverrideToVibrate ? AlertSoundMode.getar : AlertSoundMode.azan;

    if (silentOverrideToVibrate && settings.enableVibration) {
      await AudioControlService.vibrateOnce();
    }

    final voice = settings.selectedAzanVoice;
    final details = buildNotificationDetails(
      slot: AlertSlot.dhuhr,
      mode: effectiveMode,
      settings: settings,
    );

    await _plugin.show(
      9999,
      silentOverrideToVibrate
          ? 'Ujian Mod Getar • MySolat'
          : 'Ujian ${voice.title} • MySolat',
      silentOverrideToVibrate
          ? 'Telefon dalam mod Senyap/Getar — notifikasi hanya bergetar tanpa bunyi ($zoneLabel).'
          : 'Notifikasi audio tersuai (${voice.title}) untuk zon $zoneLabel sedia berfungsi.',
      details,
    );

    return audioState.ringerMode;
  }

  static String _buildTitle(
    AlertSlot slot,
    String zoneCode, {
    required bool compact,
  }) {
    if (compact) {
      return '${slot.shortName} • $zoneCode';
    }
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
    required bool compact,
  }) {
    final t = MalaysiaTime.formatTime12h(timeMyt);
    if (compact) {
      return 'Waktu ${slot.shortName} pada $t ($zoneLabel)';
    }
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
