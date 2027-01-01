import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/malaysia_time.dart';
import '../providers/app_state_provider.dart';
import '../services/azan_notification_service.dart';
import '../services/home_widget_service.dart';
import '../widgets/zone_picker_sheet.dart';

/// Skrin Tetapan Notifikasi Azan Tersuai (Makkah, Madinah, Subuh & Ringkas),
/// Peringatan Puasa (Sahur, Imsak, Berbuka), dan kawalan penyegerakan JAKIM.
class AzanSettingsScreen extends StatefulWidget {
  const AzanSettingsScreen({super.key});

  @override
  State<AzanSettingsScreen> createState() => _AzanSettingsScreenState();
}

class _AzanSettingsScreenState extends State<AzanSettingsScreen> {
  AudioPlayer? _previewPlayer;
  String? _playingAsset;

  Future<void> _togglePreview(String assetPath) async {
    try {
      if (_playingAsset == assetPath) {
        await _previewPlayer?.stop();
        if (mounted) setState(() => _playingAsset = null);
        return;
      }
      _previewPlayer ??= AudioPlayer();
      _previewPlayer!.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingAsset = null);
      });
      await _previewPlayer!.stop();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi Azan & JAKIM'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // Kad Status Zon & Sync JAKIM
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
                              '${state.scheduledNotificationsCount} notifikasi tepat dijadualkan (7 hari akan datang)',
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
                            await state.sendTestNotification();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Notifikasi ujian ${settings.selectedAzanVoice.title} telah dihantar.',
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
                          onPressed: () => _togglePreview(voice.previewAssetPath),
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
                // Suis Azan Subuh Khas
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
                        _togglePreview(AzanVoice.subuh.previewAssetPath),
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

          // Tetapan Masa Peringatan Sahur
          const Text(
            'Peringatan Berpuasa (Sahur)',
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
                    'Masa peringatan sebelum Waktu Imsak rasmi JAKIM:',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Senarai Mod Notifikasi Setiap Waktu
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
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      title: Text(
                        slot.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        currentMode == AlertSoundMode.azan
                            ? settings.voiceForSlot(slot).title
                            : currentMode.label,
                        style: TextStyle(
                          fontSize: 12,
                          color: currentMode == AlertSoundMode.senyap
                              ? AppTheme.textSecondary
                              : AppTheme.emeraldPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: SegmentedButton<AlertSoundMode>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        segments: const [
                          ButtonSegment(
                            value: AlertSoundMode.azan,
                            icon: Icon(Icons.volume_up_rounded, size: 16),
                            tooltip: 'Azan Penuh',
                          ),
                          ButtonSegment(
                            value: AlertSoundMode.ringkas,
                            icon: Icon(
                              Icons.notifications_active_outlined,
                              size: 16,
                            ),
                            tooltip: 'Nada Ringkas',
                          ),
                          ButtonSegment(
                            value: AlertSoundMode.senyap,
                            icon: Icon(
                              Icons.notifications_off_outlined,
                              size: 16,
                            ),
                            tooltip: 'Senyap',
                          ),
                        ],
                        selected: {currentMode},
                        onSelectionChanged: (s) {
                          state.updateAlertMode(slot, s.first);
                        },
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

          // Widget Skrin Utama (Pelbagai Saiz & Ikut Warna UI Telefon)
          const Text(
            'Widget Skrin Utama (Ikut Warna Telefon)',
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
                          'Material You & Mod Gelap/Cerah Automatik',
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
                    'Semua saiz widget memaparkan kesemua 8 waktu JAKIM (termasuk Imsak & Dhuha), menyorot waktu solat semasa secara automatik, dan menyesuaikan warna mengikut tema telefon anda.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.45,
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
                              onPressed: () async {
                                if (state.todayPrayer != null) {
                                  await HomeWidgetService.syncHomeWidgets(
                                    today: state.todayPrayer!,
                                    zoneDisplayLabel: state.activeZoneDisplayLabel,
                                    nowMyt: state.currentMyt,
                                    fasting: state.fastingInfo,
                                  );
                                }
                                final pinned =
                                    await HomeWidgetService.requestPinWidget(
                                  size,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        pinned
                                            ? 'Permintaan semat widget ${size.title} dihantar ke skrin utama.'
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
        ],
      ),
    );
  }
}
