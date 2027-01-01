import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/malaysia_time.dart';
import '../providers/app_state_provider.dart';
import '../services/audio_control_service.dart';
import '../services/azan_notification_service.dart';
import '../services/home_widget_service.dart';
import '../widgets/zone_picker_sheet.dart';

/// Skrin Tetapan Notifikasi Azan Tersuai (Makkah, Madinah, Subuh & Ringkas),
/// Kawalan Volume Azan & Notifikasi, Pematuhan Mod Silent/Vibrate Telefon,
/// Ubahsuai Notifikasi, dan Widget Skrin Utama Material You.
class AzanSettingsScreen extends StatefulWidget {
  const AzanSettingsScreen({super.key});

  @override
  State<AzanSettingsScreen> createState() => _AzanSettingsScreenState();
}

class _AzanSettingsScreenState extends State<AzanSettingsScreen> {
  AudioPlayer? _previewPlayer;
  String? _playingAsset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppStateProvider>().refreshDeviceAudioState();
      }
    });
  }

  Future<void> _togglePreview(String assetPath, AppStateProvider state) async {
    final settings = state.notificationSettings;
    try {
      if (_playingAsset == assetPath) {
        await _previewPlayer?.stop();
        if (mounted) setState(() => _playingAsset = null);
        return;
      }

      // Semak mod telefon sebenar: jika Silent/Vibrate & Ikut Mod Telefon aktif -> hanya getar!
      await state.refreshDeviceAudioState();
      if (settings.respectPhoneSilentMode &&
          state.deviceAudioState.ringerMode.isSilentOrVibrate) {
        if (settings.enableVibration) {
          await AudioControlService.vibrateOnce();
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Telefon dalam mod Senyap/Getar — mematuhi tetapan telefon (getar sahaja tanpa bunyi).',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      _previewPlayer ??= AudioPlayer();
      _previewPlayer!.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingAsset = null);
      });
      await _previewPlayer!.stop();
      await _previewPlayer!.setVolume(settings.azanVolume);
      setState(() => _playingAsset = assetPath);
      await _previewPlayer!.play(AssetSource(assetPath));
    } catch (e) {
      if (mounted) {
        setState(() => _playingAsset = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak dapat memainkan pratonton audio: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _previewPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final settings = state.notificationSettings;
    final ringerMode = state.deviceAudioState.ringerMode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tetapan, Azan & Widget'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // Kad Status Zon & Uji Azan
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.notifications_active_rounded,
                          color: AppTheme.emeraldDeep,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.activeZoneDisplayLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${state.scheduledNotificationsCount} notifikasi tepat dijadualkan',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => ZonePickerSheet.show(context),
                          icon: const Icon(Icons.location_on_outlined, size: 18),
                          label: const Text('Tukar Zon'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            final mode = await state.sendTestNotification();
                            if (context.mounted) {
                              final silentTriggered =
                                  settings.respectPhoneSilentMode &&
                                      mode.isSilentOrVibrate;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    silentTriggered
                                        ? 'Telefon dalam mod Senyap/Getar — notifikasi ujian dihantar secara getar sahaja.'
                                        : 'Notifikasi ujian ${settings.selectedAzanVoice.title} telah dihantar.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.emeraldPrimary,
                          ),
                          icon: const Icon(Icons.volume_up_rounded, size: 18),
                          label: const Text('Uji Azan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Kawalan Volume Azan, Volume Notifikasi & Mod Telefon (Silent/Vibrate)
          const Text(
            'Volume Azan, Notifikasi & Mod Telefon',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Mod Dering Telefon Semasa
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ringerMode.isSilentOrVibrate
                          ? AppTheme.goldSoft
                          : AppTheme.emeraldSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          ringerMode.isSilentOrVibrate
                              ? Icons.vibration_rounded
                              : Icons.volume_up_rounded,
                          size: 18,
                          color: ringerMode.isSilentOrVibrate
                              ? const Color(0xFF9A6700)
                              : AppTheme.emeraldDeep,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Status Telefon: ${ringerMode.malayLabel}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: ringerMode.isSilentOrVibrate
                                  ? const Color(0xFF9A6700)
                                  : AppTheme.emeraldDeep,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Semak semula mod telefon',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => state.refreshDeviceAudioState(),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Suis Ikut Mod Telefon (Silent/Vibrate -> Getar Sahaja)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Ikut Mod Telefon (Silent → Getar Sahaja)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: const Text(
                      'Jika telefon dalam keadaan Silent/Vibrate, Azan tidak berbunyi dan hanya bergetar mengikut tetapan telefon.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    value: settings.respectPhoneSilentMode,
                    activeThumbColor: AppTheme.emeraldPrimary,
                    onChanged: (v) => state.updateRespectPhoneSilentMode(v),
                  ),
                  const Divider(height: 12),
                  // Suis Getaran
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Getaran (Vibrate) Notifikasi',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: const Text(
                      'Aktifkan getaran apabila masuk waktu solat atau mod senyap.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    value: settings.enableVibration,
                    activeThumbColor: AppTheme.emeraldPrimary,
                    onChanged: (v) => state.updateEnableVibration(v),
                  ),
                  const Divider(height: 14),
                  // Slider Volume Azan
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.mosque_rounded,
                            size: 18,
                            color: AppTheme.emeraldPrimary,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Volume Azan',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${(settings.azanVolume * 100).round()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.emeraldDeep,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.azanVolume,
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    activeColor: AppTheme.emeraldPrimary,
                    onChanged: (val) {
                      state.updateAzanVolume(val);
                      _previewPlayer?.setVolume(val);
                    },
                  ),
                  // Slider Volume Notifikasi
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.notifications_rounded,
                            size: 18,
                            color: AppTheme.goldWarm,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Volume Notifikasi',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${(settings.notificationVolume * 100).round()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.emeraldDeep,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.notificationVolume,
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    activeColor: AppTheme.goldWarm,
                    onChanged: (val) => state.updateNotificationVolume(val),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Pilihan Audio Azan Tersuai (Makkah / Madinah / Subuh)
          const Text(
            'Pilihan Audio Azan Tersuai',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ...[AzanVoice.makkah, AzanVoice.madinah].map((voice) {
                  final isSelected = settings.selectedAzanVoice == voice;
                  final isPlaying = _playingAsset == voice.previewAssetPath;
                  return Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        leading: Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: isSelected
                              ? AppTheme.emeraldPrimary
                              : AppTheme.textSecondary,
                        ),
                        title: Text(
                          voice.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          voice.subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: isPlaying ? 'Henti pratonton' : 'Dengar pratonton',
                          onPressed: () =>
                              _togglePreview(voice.previewAssetPath, state),
                          icon: Icon(
                            isPlaying
                                ? Icons.stop_circle_rounded
                                : Icons.play_circle_fill_rounded,
                            color: isPlaying
                                ? AppTheme.dangerRed
                                : AppTheme.emeraldPrimary,
                            size: 28,
                          ),
                        ),
                        onTap: () => state.updateAzanVoice(voice),
                      ),
                      const Divider(height: 1, indent: 14, endIndent: 14),
                    ],
                  );
                }),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: _playingAsset == AzanVoice.subuh.previewAssetPath
                        ? 'Henti pratonton Azan Subuh'
                        : 'Dengar pratonton Azan Subuh',
                    onPressed: () =>
                        _togglePreview(AzanVoice.subuh.previewAssetPath, state),
                    icon: Icon(
                      _playingAsset == AzanVoice.subuh.previewAssetPath
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_fill_rounded,
                      color: _playingAsset == AzanVoice.subuh.previewAssetPath
                          ? AppTheme.dangerRed
                          : AppTheme.goldWarm,
                      size: 28,
                    ),
                  ),
                  title: const Text(
                    'Guna Azan Subuh Khas',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: const Text(
                    'Mainkan audio Azan Subuh Makkah secara automatik pada waktu Subuh',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  trailing: Switch(
                    value: settings.useDedicatedSubuhAzan,
                    activeThumbColor: AppTheme.emeraldPrimary,
                    onChanged: (v) => state.updateDedicatedSubuhAzan(v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Ubahsuai Notifikasi (Peringatan Awal, Gaya Paparan & Sahur)
          const Text(
            'Ubahsuai Notifikasi & Peringatan',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Peringatan Awal Sebelum Masuk Waktu Fardhu:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [0, 5, 10, 15].map((min) {
                      final selected = settings.preReminderMinutes == min;
                      return ChoiceChip(
                        label: Text(min == 0 ? 'Tiada' : '$min minit awal'),
                        selected: selected,
                        selectedColor: AppTheme.emeraldDeep,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppTheme.textPrimary,
                        ),
                        showCheckmark: false,
                        onSelected: (_) => state.updatePreReminderMinutes(min),
                      );
                    }).toList(),
                  ),
                  const Divider(height: 22),
                  const Text(
                    'Peringatan Sahur Sebelum Imsak JAKIM:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [15, 30, 45, 60].map((min) {
                      final selected = settings.sahurLeadMinutes == min;
                      return ChoiceChip(
                        label: Text('$min minit'),
                        selected: selected,
                        selectedColor: AppTheme.emeraldDeep,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppTheme.textPrimary,
                        ),
                        showCheckmark: false,
                        onSelected: (_) => state.updateSahurLeadMinutes(min),
                      );
                    }).toList(),
                  ),
                  const Divider(height: 22),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Gaya Teks Notifikasi Ringkas',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(
                      settings.compactNotificationText
                          ? 'Ringkas: "Zohor • WLY01 — Waktu Zohor pada 1:19 PM"'
                          : 'Lengkap: Tajuk penuh & pesanan masuk waktu / berbuka puasa',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    value: settings.compactNotificationText,
                    activeThumbColor: AppTheme.emeraldPrimary,
                    onChanged: (v) => state.updateCompactNotificationText(v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Senarai Mod Notifikasi Setiap Waktu (Azan / Ringkas / Getar / Mati)
          const Text(
            'Mod Azan & Peringatan Per Waktu',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: AlertSlot.values.asMap().entries.map((entry) {
                final idx = entry.key;
                final slot = entry.value;
                final currentMode = settings.modeFor(slot);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  slot.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              Text(
                                currentMode == AlertSoundMode.azan
                                    ? settings.voiceForSlot(slot).title
                                    : currentMode.label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: currentMode == AlertSoundMode.senyap
                                      ? AppTheme.textSecondary
                                      : AppTheme.emeraldPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<AlertSoundMode>(
                              showSelectedIcon: false,
                              style: const ButtonStyle(
                                visualDensity: VisualDensity.compact,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              segments: const [
                                ButtonSegment(
                                  value: AlertSoundMode.azan,
                                  icon: Icon(Icons.volume_up_rounded, size: 15),
                                  label: Text('Azan', style: TextStyle(fontSize: 11)),
                                ),
                                ButtonSegment(
                                  value: AlertSoundMode.ringkas,
                                  icon: Icon(
                                    Icons.notifications_active_outlined,
                                    size: 15,
                                  ),
                                  label: Text('Ringkas', style: TextStyle(fontSize: 11)),
                                ),
                                ButtonSegment(
                                  value: AlertSoundMode.getar,
                                  icon: Icon(Icons.vibration_rounded, size: 15),
                                  label: Text('Getar', style: TextStyle(fontSize: 11)),
                                ),
                                ButtonSegment(
                                  value: AlertSoundMode.senyap,
                                  icon: Icon(
                                    Icons.notifications_off_outlined,
                                    size: 15,
                                  ),
                                  label: Text('Mati', style: TextStyle(fontSize: 11)),
                                ),
                              ],
                              selected: {currentMode},
                              onSelectionChanged: (s) {
                                state.updateAlertMode(slot, s.first);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (idx < AlertSlot.values.length - 1)
                      const Divider(height: 1, indent: 14, endIndent: 14),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),

          // Widget Skrin Utama (5 Saiz, 5 Mod termasuk Tembus Pandang & 8 Pilihan Warna)
          const Text(
            'Widget Skrin Utama (Pelbagai Saiz, Mod & Warna)',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.widgets_rounded,
                        color: AppTheme.emeraldPrimary,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Widget Kaca Beku 5 Waktu + Corak Islamik Halus',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Lengkungan orbit 5 waktu fardhu (Subuh–Isyak) dengan sasaran bercahaya pada waktu seterusnya, bar teks Imsak • Syuruk • Dhuha, tarikh Hijri, dan 5 mod kaca adaptif (Kaca Gelap, Auto, Kaca Cerah, Ultra-Lutsinar & AMOLED).',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 1. Pilih Mod Kaca Adaptif Widget (5 Mod)
                  const Text(
                    'Mod Kaca & Ketelusan Widget:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: HomeWidgetMode.values.map((mode) {
                      final selected = state.widgetMode == mode;
                      return ChoiceChip(
                        label: Text(mode.label),
                        selected: selected,
                        selectedColor: AppTheme.emeraldDeep,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppTheme.textPrimary,
                        ),
                        showCheckmark: false,
                        onSelected: (_) async {
                          final prev = state.widgetMode;
                          if (prev == mode) return;
                          await state.updateWidgetMode(mode);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Mod widget ditukar kepada ${mode.label}.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  action: SnackBarAction(
                                    label: 'Buat Asal',
                                    onPressed: () =>
                                        state.updateWidgetMode(prev),
                                  ),
                                ),
                              );
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    state.widgetMode.description,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),

                  const Divider(height: 22),

                  // 2. Pilih Tema Warna Aksen Widget (8 Warna Menarik)
                  const Text(
                    'Pilihan Warna Aksen & Lengkungan Widget:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: HomeWidgetColorPreset.values.map((preset) {
                      final selected = state.widgetColorPreset == preset;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          final prev = state.widgetColorPreset;
                          if (prev == preset) return;
                          await state.updateWidgetColorPreset(preset);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Warna aksen widget ditukar kepada ${preset.label}.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  action: SnackBarAction(
                                    label: 'Buat Asal',
                                    onPressed: () =>
                                        state.updateWidgetColorPreset(prev),
                                  ),
                                ),
                              );
                          }
                        },
                        child: Container(
                          width: 78,
                          constraints: const BoxConstraints(minHeight: 68),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.emeraldSoft
                                : AppTheme.surfaceBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.emeraldPrimary
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(preset.primaryColorHex),
                                      Color(preset.secondaryColorHex),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(preset.primaryColorHex)
                                          .withValues(alpha: 0.35),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                preset.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected
                                      ? AppTheme.emeraldDeep
                                      : AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const Divider(height: 22),

                  // 3. Pilih Saiz Widget (4 Saiz Rujukan: 4x1, 2x2, 4x2, 4x4)
                  const Text(
                    'Tambah Widget ke Skrin Utama (4 Pilihan Saiz):',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...HomeWidgetSize.values.map((size) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    size.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    size.subtitle,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(76, 44),
                              ),
                              onPressed: () async {
                                if (state.todayPrayer != null) {
                                  await HomeWidgetService.syncHomeWidgets(
                                    today: state.todayPrayer!,
                                    tomorrow: state.tomorrowPrayer,
                                    zoneDisplayLabel:
                                        state.activeZoneDisplayLabel,
                                    zoneCode: state.activeZone.code,
                                    zoneLocation: state.localityName ??
                                        state.activeZone.negeri,
                                    nowMyt: state.currentMyt,
                                    fasting: state.fastingInfo,
                                    qiblaBearingDegrees:
                                        state.qiblaBearingDegrees,
                                    mode: state.widgetMode,
                                    colorPreset: state.widgetColorPreset,
                                  );
                                }
                                final pinned =
                                    await HomeWidgetService.requestPinWidget(
                                  size,
                                );
                                if (context.mounted) {
                                  final isIos = Theme.of(context).platform ==
                                      TargetPlatform.iOS;
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          pinned
                                              ? 'Permintaan semat widget ${size.title} (${state.widgetMode.label}) dihantar.'
                                              : isIos
                                                  ? 'Pada iPhone/iPad: tekan lama skrin utama > ketik + > cari MySolat untuk tambah widget.'
                                                  : 'Tekan lama skrin utama telefon > Widgets > MySolat untuk tambah ${size.title}.',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                }
                              },
                              child: const Text(
                                'Tambah',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Maklumat Penyegerakan Harian JAKIM
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        color: AppTheme.emeraldPrimary,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Penyegerakan Harian JAKIM',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'MySolat menyemak dan menarik data waktu solat rasmi terus daripada e-Solat JAKIM setiap hari (serta setiap kali zon GPS anda bertukar), kemudian menjadualkan semula penggera Azan, Imsak & Berbuka mengikut Waktu Piawai Malaysia (UTC+8).\n\nSumber aktif: ${state.dataSourceLabel}\nTerakhir disegerak: ${state.lastSyncedAt != null ? MalaysiaTime.formatTime12h(state.lastSyncedAt!) : 'Belum disegerak'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                      ),
                      onPressed: state.isSyncing
                          ? null
                          : () => state.syncJakimDailyIfNeeded(force: true),
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: Text(
                        state.isSyncing
                            ? 'Sedang menyegerak...'
                            : 'Segerak Data JAKIM Sekarang',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Kad Tentang Aplikasi & Hak Cipta Pembangun
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/images/mysolat_logo.png',
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 52,
                        height: 52,
                        color: AppTheme.emeraldSoft,
                        child: const Icon(
                          Icons.mosque_rounded,
                          color: AppTheme.emeraldDeep,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MySolat Malaysia (v1.0.6)',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Copyright © 2027 by @mujahidubaidillah',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.emeraldPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Dibangunkan oleh @mujahidubaidillah • Hak Cipta Terpelihara',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
