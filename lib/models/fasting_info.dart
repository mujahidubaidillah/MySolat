import '../core/utils/hijri_helper.dart';
import 'daily_prayer_time.dart';

enum FastingPhase {
  /// Sebelum Imsak (masa bersahur)
  masaSahur,

  /// Antara Imsak dan Subuh (10 minit berjaga-jaga sebelum masuk Subuh)
  waktuImsak,

  /// Antara Subuh dan Maghrib (tempoh berpuasa)
  sedangBerpuasa,

  /// Selepas Maghrib (waktu berbuka / malam)
  selepasBerbuka,
}

/// Model komprehensif waktu-waktu penting untuk berpuasa harian berdasarkan
/// jadual rasmi JAKIM (Imsak, Subuh, Maghrib) serta tarikh Hijri semasa.
class FastingInfo {
  final DateTime sahurReminderTime;
  final DateTime imsakTime;
  final DateTime mulaPuasaTime; // Subuh (Fajr)
  final DateTime berbukaTime; // Maghrib (Iftar)
  final Duration totalFastingDuration;
  final FastingPhase currentPhase;
  final String phaseTitle;
  final String nextMilestoneLabel;
  final DateTime? nextMilestoneTime;
  final Duration? countdownToNextMilestone;
  final double daylightProgress; // 0.0..1.0 antara Subuh dan Maghrib
  final HijriDate hijriDate;
  final FastingDayClassification dayClassification;

  const FastingInfo({
    required this.sahurReminderTime,
    required this.imsakTime,
    required this.mulaPuasaTime,
    required this.berbukaTime,
    required this.totalFastingDuration,
    required this.currentPhase,
    required this.phaseTitle,
    required this.nextMilestoneLabel,
    required this.nextMilestoneTime,
    required this.countdownToNextMilestone,
    required this.daylightProgress,
    required this.hijriDate,
    required this.dayClassification,
  });

  factory FastingInfo.fromPrayerTimes({
    required DailyPrayerTime today,
    DailyPrayerTime? tomorrow,
    required DateTime now,
    int sahurLeadMinutes = 30,
  }) {
    final sahurTime = today.imsak.subtract(Duration(minutes: sahurLeadMinutes));
    final imsak = today.imsak;
    final fajr = today.fajr;
    final maghrib = today.maghrib;
    final totalDuration = maghrib.difference(fajr);

    final hijri = HijriHelper.parseJakimHijri(today.hijri) ??
        HijriHelper.fromGregorianFallback(today.date);
    final classification = HijriHelper.classifyFastingDay(hijri, today.date);

    FastingPhase phase;
    String phaseTitle;
    String nextLabel;
    DateTime? nextTime;
    double progress;

    if (now.isBefore(imsak)) {
      phase = FastingPhase.masaSahur;
      phaseTitle = 'Masa Bersahur';
      nextLabel = 'Menuju Imsak';
      nextTime = imsak;
      progress = 0.0;
    } else if (now.isBefore(fajr)) {
      phase = FastingPhase.waktuImsak;
      phaseTitle = 'Waktu Imsak (Bersedia Subuh)';
      nextLabel = 'Mula Puasa (Subuh)';
      nextTime = fajr;
      progress = 0.0;
    } else if (now.isBefore(maghrib)) {
      phase = FastingPhase.sedangBerpuasa;
      phaseTitle = 'Tempoh Berpuasa';
      nextLabel = 'Berbuka Puasa (Maghrib)';
      nextTime = maghrib;
      final elapsedSec = now.difference(fajr).inSeconds;
      final totalSec = totalDuration.inSeconds;
      progress = totalSec > 0 ? (elapsedSec / totalSec).clamp(0.0, 1.0) : 0.0;
    } else {
      phase = FastingPhase.selepasBerbuka;
      phaseTitle = 'Waktu Berbuka & Malam';
      if (tomorrow != null) {
        nextLabel = 'Imsak Esok';
        nextTime = tomorrow.imsak;
      } else {
        nextLabel = 'Imsak Esok (Anggaran)';
        nextTime = imsak.add(const Duration(days: 1));
      }
      progress = 1.0;
    }

    final countdown = nextTime.difference(now);

    return FastingInfo(
      sahurReminderTime: sahurTime,
      imsakTime: imsak,
      mulaPuasaTime: fajr,
      berbukaTime: maghrib,
      totalFastingDuration: totalDuration,
      currentPhase: phase,
      phaseTitle: phaseTitle,
      nextMilestoneLabel: nextLabel,
      nextMilestoneTime: nextTime,
      countdownToNextMilestone: countdown.isNegative ? Duration.zero : countdown,
      daylightProgress: progress,
      hijriDate: hijri,
      dayClassification: classification,
    );
  }
}
