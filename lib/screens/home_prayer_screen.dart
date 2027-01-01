import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/hijri_helper.dart';
import '../core/utils/malaysia_time.dart';
import '../data/doa_repository.dart';
import '../models/daily_prayer_time.dart';
import '../models/doa_item.dart';
import '../models/fasting_info.dart';
import '../providers/app_state_provider.dart';
import '../services/azan_notification_service.dart';
import '../widgets/islamic_malay_pattern.dart';
import '../widgets/zone_picker_sheet.dart';

/// Skrin Utama: Waktu Solat Rasmi JAKIM, Auto-GPS Zon, Waktu Puasa & Doa Hari Ini.
class HomePrayerScreen extends StatelessWidget {
  final VoidCallback? onOpenFastingDuas;
  final VoidCallback? onOpenAllDuas;
  final VoidCallback? onOpenSettings;

  const HomePrayerScreen({
    super.key,
    this.onOpenFastingDuas,
    this.onOpenAllDuas,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final today = state.todayPrayer;
    final fasting = state.fastingInfo;

    return Scaffold(
      body: RefreshIndicator(
        color: AppTheme.emeraldPrimary,
        onRefresh: () async {
          if (state.autoGpsEnabled) {
            await state.detectLocationAndSync();
          } else {
            await state.syncJakimDailyIfNeeded(force: true);
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _HeroHeader(
                state: state,
                today: today,
                fasting: fasting,
                onOpenSettings: onOpenSettings,
              ),
            ),
            if (state.errorMessage != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _NoticeBanner(
                    icon: Icons.warning_amber_rounded,
                    color: AppTheme.dangerRed,
                    bgColor: AppTheme.dangerSoft,
                    text: state.errorMessage!,
                  ),
                ),
              ),
            if (fasting != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _FastingHighlightsCard(
                    fasting: fasting,
                    onOpenFastingDuas: onOpenFastingDuas,
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Jadual Waktu Solat Hari Ini',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (state.isSyncing)
                      const Row(
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.emeraldPrimary,
                            ),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Menyegerak JAKIM...',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.emeraldPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    else
                      TextButton.icon(
                        onPressed: () =>
                            state.syncJakimDailyIfNeeded(force: true),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.sync_rounded, size: 16),
                        label: const Text(
                          'Kemas Kini',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (today == null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: state.isInitializing || state.isSyncing
                        ? const Column(
                            children: [
                              CircularProgressIndicator(
                                color: AppTheme.emeraldPrimary,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Memuatkan waktu solat terkini daripada JAKIM...',
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 42,
                                color: AppTheme.textSecondary,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Tiada jadual waktu solat lagi untuk zon ini.',
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () =>
                                    state.syncJakimDailyIfNeeded(force: true),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Cuba Muat Semula JAKIM'),
                              ),
                            ],
                          ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                sliver: SliverList.separated(
                  itemCount: today.allEntries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = today.allEntries[index];
                    final nextEntry = state.nextPrayerEntry;
                    final isNext = nextEntry != null &&
                        nextEntry.key == entry.key &&
                        nextEntry.time.day == entry.time.day;
                    final currentKey = today.currentPrayerKey(state.currentMyt);
                    final isCurrent = currentKey == entry.key;

                    final slot = _mapPrayerKeyToAlertSlot(entry.key);
                    final alertMode = slot != null
                        ? state.notificationSettings.modeFor(slot)
                        : null;

                    return _PrayerTimeRowCard(
                      entry: entry,
                      isNext: isNext,
                      isCurrent: isCurrent,
                      alertMode: alertMode,
                      onCycleAlert: slot == null
                          ? null
                          : () {
                              final nextMode = switch (alertMode!) {
                                AlertSoundMode.azan => AlertSoundMode.ringkas,
                                AlertSoundMode.ringkas => AlertSoundMode.getar,
                                AlertSoundMode.getar => AlertSoundMode.senyap,
                                AlertSoundMode.senyap => AlertSoundMode.azan,
                              };
                              state.updateAlertMode(slot, nextMode);
                            },
                    );
                  },
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: _DoaOfTheDayCard(
                  doa: DoaRepository.doaOfTheDay(state.currentMyt),
                  isFavorite: state.favoriteDoaIds.contains(
                    DoaRepository.doaOfTheDay(state.currentMyt).id,
                  ),
                  onToggleFavorite: () => state.toggleFavoriteDoa(
                    DoaRepository.doaOfTheDay(state.currentMyt).id,
                  ),
                  onOpenAllDuas: onOpenAllDuas,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                child: _SyncVerificationFooter(state: state),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static AlertSlot? _mapPrayerKeyToAlertSlot(PrayerKey key) {
    switch (key) {
      case PrayerKey.imsak:
        return AlertSlot.imsak;
      case PrayerKey.fajr:
        return AlertSlot.fajr;
      case PrayerKey.syuruk:
        return AlertSlot.syuruk;
      case PrayerKey.dhuhr:
        return AlertSlot.dhuhr;
      case PrayerKey.asr:
        return AlertSlot.asr;
      case PrayerKey.maghrib:
        return AlertSlot.maghrib;
      case PrayerKey.isha:
        return AlertSlot.isha;
      case PrayerKey.dhuha:
        return null;
    }
  }
}

class _HeroHeader extends StatelessWidget {
  final AppStateProvider state;
  final DailyPrayerTime? today;
  final FastingInfo? fasting;
  final VoidCallback? onOpenSettings;

  const _HeroHeader({
    required this.state,
    required this.today,
    required this.fasting,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final next = state.nextPrayerEntry;
    final countdown = MalaysiaTime.formatCountdown(state.countdownToNextPrayer);
    final hijriText = fasting?.hijriDate.formatted ??
        HijriHelper.fromGregorianFallback(state.currentMyt).formatted;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF043B2C),
              AppTheme.emeraldDeep,
              Color(0xFF0D7A5F),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Corak Islamik Bintang 8-Bucu & Songket / Pucuk Rebung Melayu halus
            const Positioned.fill(
              child: IslamicMalayPatternOverlay(
                color: Color(0xFFFDE68A),
                opacity: 0.085,
                tileSize: 66,
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Baris Atas: Logo MySolat + Lokasi Zon JAKIM + Auto-GPS + Tetapan
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.asset(
                      'assets/images/mysolat_logo.png',
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 42,
                        height: 42,
                        color: Colors.white24,
                        child: const Icon(
                          Icons.mosque_rounded,
                          color: Color(0xFFFDE68A),
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => ZonePickerSheet.show(context),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              state.autoGpsEnabled
                                  ? Icons.gps_fixed_rounded
                                  : Icons.location_on_rounded,
                              color: const Color(0xFFFCD34D),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.activeZoneDisplayLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    state.activeZone.daerah,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.78),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.white70,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Kesan Zon GPS Semasa',
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: state.isDetectingGps
                            ? null
                            : () => state.detectLocationAndSync(),
                        child: SizedBox(
                          width: 46,
                          height: 46,
                          child: Center(
                            child: state.isDetectingGps
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.my_location_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onOpenSettings != null) ...[
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'Buka Tetapan, Azan dan Widget',
                      child: Tooltip(
                        message: 'Tetapan, Azan & Widget',
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: onOpenSettings,
                            child: const SizedBox(
                              width: 46,
                              height: 46,
                              child: Center(
                                child: Icon(
                                  Icons.settings_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              // Tarikh Hijri Rasmi + Tarikh Masihi
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFCD34D).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            hijriText,
                            style: const TextStyle(
                              color: Color(0xFFFDE68A),
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          MalaysiaTime.formatFullMalayDate(state.currentMyt),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'WAKTU SEMASA (MYT)',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 10,
                          letterSpacing: 0.6,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        MalaysiaTime.formatTime12h(state.currentMyt),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Kotak Countdown Waktu Solat Seterusnya
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            next != null
                                ? 'WAKTU SETERUSNYA • ${next.key.malayName.toUpperCase()}'
                                : 'WAKTU SOLAT JAKIM',
                            style: const TextStyle(
                              color: Color(0xFFA7F3D0),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            next != null
                                ? MalaysiaTime.formatTime12h(next.time)
                                : '--:--',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Baki Masa',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '-$countdown',
                            style: const TextStyle(
                              color: Color(0xFFFDE68A),
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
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
      ),
    );
  }
}

/// Kad Waktu Penting Untuk Berpuasa: Sahur, Imsak, Subuh, Berbuka (Maghrib),
/// countdown berbuka/imsak, tempoh puasa, serta status puasa Hijri hari ini.
class _FastingHighlightsCard extends StatelessWidget {
  final FastingInfo fasting;
  final VoidCallback? onOpenFastingDuas;

  const _FastingHighlightsCard({
    required this.fasting,
    this.onOpenFastingDuas,
  });

  @override
  Widget build(BuildContext context) {
    final classification = fasting.dayClassification;
    final badgeBg = classification.isForbidden
        ? AppTheme.dangerSoft
        : (classification.isRecommended
            ? AppTheme.goldSoft
            : AppTheme.emeraldSoft);
    final badgeFg = classification.isForbidden
        ? AppTheme.dangerRed
        : (classification.isRecommended
            ? const Color(0xFF9A6700)
            : AppTheme.emeraldDeep);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.goldSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.nights_stay_rounded,
                    color: AppTheme.goldWarm,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Waktu Penting Berpuasa',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Imsak, Mula Puasa & Berbuka mengikut JAKIM',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onOpenFastingDuas != null)
                  TextButton(
                    onPressed: onOpenFastingDuas,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      backgroundColor: AppTheme.emeraldSoft,
                      foregroundColor: AppTheme.emeraldDeep,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Doa Puasa',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Status Hari Puasa berdasarkan Tarikh Hijri
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    classification.isForbidden
                        ? Icons.block_rounded
                        : (classification.isRecommended
                            ? Icons.auto_awesome_rounded
                            : Icons.info_outline_rounded),
                    size: 16,
                    color: badgeFg,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      classification.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // 4 Petak Masa Penting Puasa: Sahur, Imsak, Subuh, Berbuka
            Row(
              children: [
                Expanded(
                  child: _FastingTimeTile(
                    label: 'Sahur',
                    time: MalaysiaTime.formatTime12h(fasting.sahurReminderTime),
                    highlight: fasting.currentPhase == FastingPhase.masaSahur,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _FastingTimeTile(
                    label: 'Imsak',
                    time: MalaysiaTime.formatTime12h(fasting.imsakTime),
                    highlight: fasting.currentPhase == FastingPhase.waktuImsak,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _FastingTimeTile(
                    label: 'Subuh',
                    time: MalaysiaTime.formatTime12h(fasting.mulaPuasaTime),
                    highlight: false,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _FastingTimeTile(
                    label: 'Berbuka',
                    time: MalaysiaTime.formatTime12h(fasting.berbukaTime),
                    highlight:
                        fasting.currentPhase == FastingPhase.sedangBerpuasa,
                    isGold: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Bar Kemajuan & Countdown Berbuka / Imsak
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    fasting.nextMilestoneLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  fasting.countdownToNextMilestone != null
                      ? MalaysiaTime.formatCountdown(
                          fasting.countdownToNextMilestone!,
                        )
                      : '--:--:--',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.emeraldPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: fasting.daylightProgress,
                minHeight: 7,
                backgroundColor: AppTheme.emeraldSoft,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.emeraldPrimary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Tempoh puasa hari ini: ${MalaysiaTime.formatDurationMalay(fasting.totalFastingDuration)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(fasting.daylightProgress * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FastingTimeTile extends StatelessWidget {
  final String label;
  final String time;
  final bool highlight;
  final bool isGold;

  const _FastingTimeTile({
    required this.label,
    required this.time,
    this.highlight = false,
    this.isGold = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = highlight
        ? (isGold ? AppTheme.goldSoft : AppTheme.emeraldSoft)
        : AppTheme.surfaceBg;
    final border = highlight
        ? (isGold ? AppTheme.goldWarm : AppTheme.emeraldPrimary)
        : Colors.transparent;
    final textCol = isGold && highlight
        ? const Color(0xFF9A6700)
        : (highlight ? AppTheme.emeraldDeep : AppTheme.textPrimary);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.2),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: highlight ? textCol : AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              time,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: textCol,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerTimeRowCard extends StatelessWidget {
  final PrayerEntry entry;
  final bool isNext;
  final bool isCurrent;
  final AlertSoundMode? alertMode;
  final VoidCallback? onCycleAlert;

  const _PrayerTimeRowCard({
    required this.entry,
    required this.isNext,
    required this.isCurrent,
    required this.alertMode,
    required this.onCycleAlert,
  });

  @override
  Widget build(BuildContext context) {
    final key = entry.key;
    final bgColor = isNext
        ? AppTheme.emeraldDeep
        : (isCurrent ? AppTheme.emeraldSoft : Colors.white);
    final titleColor = isNext ? Colors.white : AppTheme.textPrimary;
    final subColor = isNext ? Colors.white70 : AppTheme.textSecondary;

    IconData bellIcon = Icons.notifications_off_outlined;
    Color bellColor = isNext ? Colors.white54 : Colors.grey.shade400;
    if (alertMode == AlertSoundMode.azan) {
      bellIcon = Icons.volume_up_rounded;
      bellColor = isNext ? const Color(0xFFFDE68A) : AppTheme.emeraldPrimary;
    } else if (alertMode == AlertSoundMode.ringkas) {
      bellIcon = Icons.notifications_active_outlined;
      bellColor = isNext ? const Color(0xFFA7F3D0) : AppTheme.goldWarm;
    } else if (alertMode == AlertSoundMode.getar) {
      bellIcon = Icons.vibration_rounded;
      bellColor = isNext ? const Color(0xFFA7F3D0) : AppTheme.emeraldPrimary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isNext
              ? AppTheme.emeraldDeep
              : (isCurrent
                  ? AppTheme.emeraldPrimary
                  : const Color(0xFFE3ECE8)),
          width: isNext || isCurrent ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isNext
                  ? Colors.white.withValues(alpha: 0.16)
                  : (key.isFastingMilestone
                      ? AppTheme.goldSoft
                      : AppTheme.surfaceBg),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _iconForPrayer(key),
              size: 20,
              color: isNext
                  ? const Color(0xFFFDE68A)
                  : (key.isFastingMilestone
                      ? AppTheme.goldWarm
                      : AppTheme.emeraldPrimary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      key.malayName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (key == PrayerKey.imsak || key == PrayerKey.maghrib)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isNext
                              ? Colors.white.withValues(alpha: 0.2)
                              : AppTheme.goldSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          key == PrayerKey.imsak ? 'SAHUR' : 'BERBUKA',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: isNext
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFF9A6700),
                          ),
                        ),
                      ),
                    if (isNext) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'SETERUSNYA',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  key.shortSubtitle,
                  style: TextStyle(fontSize: 11.5, color: subColor),
                ),
              ],
            ),
          ),
          Text(
            MalaysiaTime.formatTime12h(entry.time),
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: titleColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (onCycleAlert != null) ...[
            const SizedBox(width: 6),
            IconButton(
              onPressed: onCycleAlert,
              tooltip: 'Tukar mod notifikasi (${alertMode?.label})',
              visualDensity: VisualDensity.compact,
              icon: Icon(bellIcon, color: bellColor, size: 21),
            ),
          ],
        ],
      ),
    );
  }

  static IconData _iconForPrayer(PrayerKey key) {
    switch (key) {
      case PrayerKey.imsak:
        return Icons.restaurant_rounded;
      case PrayerKey.fajr:
        return Icons.wb_twilight_rounded;
      case PrayerKey.syuruk:
        return Icons.wb_sunny_outlined;
      case PrayerKey.dhuha:
        return Icons.light_mode_rounded;
      case PrayerKey.dhuhr:
        return Icons.wb_sunny_rounded;
      case PrayerKey.asr:
        return Icons.sunny_snowing;
      case PrayerKey.maghrib:
        return Icons.nights_stay_outlined;
      case PrayerKey.isha:
        return Icons.dark_mode_rounded;
    }
  }
}

class _SyncVerificationFooter extends StatelessWidget {
  final AppStateProvider state;

  const _SyncVerificationFooter({required this.state});

  @override
  Widget build(BuildContext context) {
    final syncedLabel = state.lastSyncedAt != null
        ? '${MalaysiaTime.formatFullMalayDate(state.lastSyncedAt!)} • ${MalaysiaTime.formatTime12h(state.lastSyncedAt!)}'
        : 'Belum disegerakkan';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3ECE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: AppTheme.emeraldPrimary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sumber Rasmi: ${state.dataSourceLabel}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Kaedah Zon: ${state.resolutionMethod}\nDisegerakkan: $syncedLabel',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
              height: 1.45,
            ),
          ),
          const Divider(height: 18, color: Color(0xFFE3ECE8)),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  'MySolat Malaysia • Copyright © 2027 by @mujahidubaidillah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.emeraldDeep,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bgColor;
  final String text;

  const _NoticeBanner({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kad "Doa Hari Ini" (Doa of the Day) yang bertukar automatik setiap hari
/// dengan hiasan corak Islamik & motif Songket Melayu tradisional Malaysia.
class _DoaOfTheDayCard extends StatelessWidget {
  final DoaItem doa;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onOpenAllDuas;

  const _DoaOfTheDayCard({
    required this.doa,
    required this.isFavorite,
    required this.onToggleFavorite,
    this.onOpenAllDuas,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IslamicMalayPatternOverlay(
              color: AppTheme.goldWarm,
              opacity: 0.06,
              tileSize: 58,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.emeraldDeep, AppTheme.emeraldPrimary],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13,
                            color: Color(0xFFFDE68A),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'DOA HARI INI',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: Color(0xFFFDE68A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Salin Doa Hari Ini',
                      onPressed: () {
                        final text =
                            '${doa.title}\n\n${doa.arabic}\n\n${doa.rumi}\n\nMaksud: ${doa.translation}\n(${doa.reference})';
                        Clipboard.setData(ClipboardData(text: text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${doa.title} disalin ke papan keratan.'),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.copy_rounded,
                        size: 18,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Simpan kegemaran',
                      onPressed: onToggleFavorite,
                      icon: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color: isFavorite
                            ? Colors.redAccent
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  doa.title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                const MalayOrnamentDivider(),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.emeraldSoft.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.goldWarm.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    doa.arabic,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: AppTheme.arabicStyle(fontSize: 22),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  doa.rumi,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.emeraldDeep,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  doa.translation,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textPrimary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        doa.reference,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    if (onOpenAllDuas != null)
                      TextButton.icon(
                        onPressed: onOpenAllDuas,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.menu_book_rounded, size: 15),
                        label: const Text(
                          'Semua Doa',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
