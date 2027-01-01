import 'package:flutter/services.dart';

enum PhoneRingerMode {
  normal,
  vibrate,
  silent,
}

extension PhoneRingerModeMeta on PhoneRingerMode {
  String get malayLabel {
    switch (this) {
      case PhoneRingerMode.normal:
        return 'Mod Normal (Bunyi Aktif)';
      case PhoneRingerMode.vibrate:
        return 'Mod Getar (Vibrate Sahaja)';
      case PhoneRingerMode.silent:
        return 'Mod Senyap (Silent — Getar Sahaja)';
    }
  }

  bool get isSilentOrVibrate =>
      this == PhoneRingerMode.silent || this == PhoneRingerMode.vibrate;
}

class DeviceAudioState {
  final PhoneRingerMode ringerMode;
  final double notificationVolume;
  final double alarmVolume;
  final double mediaVolume;

  const DeviceAudioState({
    required this.ringerMode,
    required this.notificationVolume,
    required this.alarmVolume,
    required this.mediaVolume,
  });

  static const DeviceAudioState fallback = DeviceAudioState(
    ringerMode: PhoneRingerMode.normal,
    notificationVolume: 0.75,
    alarmVolume: 0.85,
    mediaVolume: 0.8,
  );
}

/// Servis jambatan kawalan volume Azan, volume notifikasi sistem, dan
/// pengesanan mod dering telefon (Normal / Vibrate / Silent).
class AudioControlService {
  static const MethodChannel _channel =
      MethodChannel('my.noorsolat/audio_control');

  AudioControlService._();

  static Future<DeviceAudioState> getAudioState() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getAudioState');
      if (raw == null) return DeviceAudioState.fallback;
      final ringerStr = (raw['ringerMode'] ?? 'normal').toString();
      final ringerMode = switch (ringerStr) {
        'silent' => PhoneRingerMode.silent,
        'vibrate' => PhoneRingerMode.vibrate,
        _ => PhoneRingerMode.normal,
      };
      return DeviceAudioState(
        ringerMode: ringerMode,
        notificationVolume:
            ((raw['notificationVolume'] as num?)?.toDouble() ?? 0.75)
                .clamp(0.0, 1.0),
        alarmVolume:
            ((raw['alarmVolume'] as num?)?.toDouble() ?? 0.85).clamp(0.0, 1.0),
        mediaVolume:
            ((raw['mediaVolume'] as num?)?.toDouble() ?? 0.8).clamp(0.0, 1.0),
      );
    } catch (_) {
      return DeviceAudioState.fallback;
    }
  }

  static Future<void> setNotificationVolume(double volume) async {
    try {
      await _channel.invokeMethod<bool>(
        'setNotificationVolume',
        <String, Object>{'volume': volume.clamp(0.0, 1.0)},
      );
    } catch (_) {}
  }

  static Future<void> setAzanVolume(
    double volume, {
    required bool respectSilentMode,
  }) async {
    try {
      await _channel.invokeMethod<bool>(
        'setAzanVolume',
        <String, Object>{
          'volume': volume.clamp(0.0, 1.0),
          'respectSilentMode': respectSilentMode,
        },
      );
    } catch (_) {}
  }

  static Future<void> vibrateOnce() async {
    try {
      await _channel.invokeMethod<bool>('vibrateOnce');
    } catch (_) {}
  }
}
