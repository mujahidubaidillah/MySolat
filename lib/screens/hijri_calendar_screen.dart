import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/hijri_helper.dart';
import '../core/utils/malaysia_time.dart';
import '../models/daily_prayer_time.dart';
import '../providers/app_state_provider.dart';

/// Skrin Kalendar Hijri & Masihi lengkap dengan penandaan hari-hari penting Islam,
/// hari Puasa Wajib/Sunat/Haram Berpuasa, serta waktu solat JAKIM bagi setiap tarikh.
class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDate;
  bool _loadingMonth = false;

  @override
  void initState() {
    super.initState();
    final nowMyt = MalaysiaTime.now();
    _focusedMonth = DateTime(nowMyt.year, nowMyt.month, 1);
    _selectedDate = DateTime(nowMyt.year, nowMyt.month, nowMyt.day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMonth(_focusedMonth.year, _focusedMonth.month);
    });
  }

  Future<void> _loadMonth(int year, int month) async {
    if (!mounted) return;
    setState(() => _loadingMonth = true);
    await context.read<AppStateProvider>().ensureMonthCached(year, month);
    if (mounted) {
      setState(() => _loadingMonth = false);
    }
  }

  void _changeMonth(int delta) {
    final next = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    setState(() {
      _focusedMonth = next;
      _selectedDate = next;
    });
    _loadMonth(next.year, next.month);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final nowMyt = state.currentMyt;
    final todayIso = MalaysiaTime.formatIsoDate(nowMyt);

    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    // Isnin = 1 .. Ahad = 7 -> offset 0..6
    final firstWeekdayOffset = _focusedMonth.weekday - 1;

    // Kenal pasti julat bulan Hijri yang wujud dalam bulan Masihi ini
    final firstDayDate = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final lastDayDate =
        DateTime(_focusedMonth.year, _focusedMonth.month, daysInMonth);
    final firstHijri = _resolveHijri(firstDayDate, state);
    final lastHijri = _resolveHijri(lastDayDate, state);
    final hijriHeader = firstHijri.month == lastHijri.month
        ? '${firstHijri.monthName} ${firstHijri.year}H'
        : '${firstHijri.monthName} – ${lastHijri.monthName} ${lastHijri.year}H';

    final selectedIso = MalaysiaTime.formatIsoDate(_selectedDate);
    final selectedPrayer = state.cachedDaysByIso[selectedIso];
    final selectedHijri = _resolveHijri(_selectedDate, state);
    final selectedFasting =
        HijriHelper.classifyFastingDay(selectedHijri, _selectedDate);
    final selectedEvent = HijriHelper.eventFor(selectedHijri);

    // Kumpulkan semua peristiwa penting dalam bulan yang dipaparkan
    final monthEvents = <(DateTime, HijriDate, IslamicEvent)>[];
    for (int d = 1; d <= daysInMonth; d++) {
      final dt = DateTime(_focusedMonth.year, _focusedMonth.month, d);
      final h = _resolveHijri(dt, state);
      final ev = HijriHelper.eventFor(h);
      if (ev != null) {
        monthEvents.add((dt, h, ev));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalendar Hijri & Puasa'),
        actions: [
          TextButton(
            onPressed: () {
              final now = MalaysiaTime.now();
              setState(() {
                _focusedMonth = DateTime(now.year, now.month, 1);
                _selectedDate = DateTime(now.year, now.month, now.day);
              });
              _loadMonth(now.year, now.month);
            },
            child: const Text(
              'Hari Ini',
              style: TextStyle(
                color: Color(0xFFFDE68A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Kad Grid Kalendar
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => _changeMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '${MalaysiaTime.malayGregorianMonth(_focusedMonth.month)} ${_focusedMonth.year}',
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      hijriHeader,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.emeraldPrimary,
                                      ),
                                    ),
                                  ),
                                  if (_loadingMonth) ...[
                                    const SizedBox(width: 6),
                                    const SizedBox(
                                      width: 11,
                                      height: 11,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.6,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _changeMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Header Hari Minggu
                    const Row(
                      children: [
                        _WeekdayLabel('Isn'),
                        _WeekdayLabel('Sel'),
                        _WeekdayLabel('Rab'),
                        _WeekdayLabel('Kha'),
                        _WeekdayLabel('Jum', isFriday: true),
                        _WeekdayLabel('Sab'),
                        _WeekdayLabel('Ahd'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        childAspectRatio: 0.86,
                      ),
                      itemCount: firstWeekdayOffset + daysInMonth,
                      itemBuilder: (context, idx) {
                        if (idx < firstWeekdayOffset) {
                          return const SizedBox.shrink();
                        }
                        final dayNum = idx - firstWeekdayOffset + 1;
                        final dt = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month,
                          dayNum,
                        );
                        final iso = MalaysiaTime.formatIsoDate(dt);
                        final hijri = _resolveHijri(dt, state);
                        final fasting =
                            HijriHelper.classifyFastingDay(hijri, dt);
                        final hasEvent = HijriHelper.eventFor(hijri) != null;

                        final isToday = iso == todayIso;
                        final isSelected = iso == selectedIso;

                        Color? dotColor;
                        if (fasting.isForbidden) {
                          dotColor = AppTheme.dangerRed;
                        } else if (fasting.category ==
                            FastingDayCategory.wajibRamadhan) {
                          dotColor = AppTheme.emeraldPrimary;
                        } else if (fasting.isRecommended) {
                          dotColor = AppTheme.goldWarm;
                        }

                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _selectedDate = dt),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppTheme.emeraldDeep
                                  : (isToday
                                      ? AppTheme.emeraldSoft
                                      : Colors.transparent),
                              borderRadius: BorderRadius.circular(12),
                              border: isToday && !isSelected
                                  ? Border.all(
                                      color: AppTheme.emeraldPrimary,
                                      width: 1.4,
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$dayNum',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: isSelected
                                        ? Colors.white
                                        : AppTheme.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${hijri.day}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? const Color(0xFFFDE68A)
                                        : AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (dotColor != null)
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFFFDE68A)
                                              : dotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (hasEvent) ...[
                                      if (dotColor != null)
                                        const SizedBox(width: 2),
                                      Icon(
                                        Icons.star_rounded,
                                        size: 8,
                                        color: isSelected
                                            ? Colors.white
                                            : AppTheme.emeraldPrimary,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    // Petunjuk Warna Puasa
                    const Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        _LegendDot(
                          color: AppTheme.emeraldPrimary,
                          label: 'Puasa Wajib Ramadhan',
                        ),
                        _LegendDot(
                          color: AppTheme.goldWarm,
                          label: 'Puasa Sunat / Ayyamul Bidh',
                        ),
                        _LegendDot(
                          color: AppTheme.dangerRed,
                          label: 'Haram Berpuasa',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Butiran Tarikh Terpilih (Hijri, Status Puasa & Waktu Solat JAKIM)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedHijri.formatted,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.emeraldDeep,
                                ),
                              ),
                              Text(
                                MalaysiaTime.formatFullMalayDate(_selectedDate),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selectedHijri.isOfficialJakim)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.emeraldSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Takwim JAKIM',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.emeraldDeep,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selectedFasting.isForbidden
                            ? AppTheme.dangerSoft
                            : (selectedFasting.isRecommended
                                ? AppTheme.goldSoft
                                : AppTheme.surfaceBg),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedFasting.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: selectedFasting.isForbidden
                                  ? AppTheme.dangerRed
                                  : (selectedFasting.isRecommended
                                      ? const Color(0xFF9A6700)
                                      : AppTheme.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            selectedFasting.detail,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectedEvent != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: AppTheme.emeraldDeep,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selectedEvent.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: AppTheme.emeraldDeep,
                                    ),
                                  ),
                                  Text(
                                    selectedEvent.description,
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
                      ),
                    ],
                    if (selectedPrayer != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Waktu Solat & Puasa (${state.activeZone.code})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _CompactPrayerGrid(prayer: selectedPrayer),
                    ],
                  ],
                ),
              ),
            ),

            if (monthEvents.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Tarikh Penting Islam Bulan Ini',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...monthEvents.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${item.$1.day}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  height: 1.1,
                                  color: AppTheme.emeraldDeep,
                                ),
                              ),
                              Text(
                                item.$2.shortFormatted,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  height: 1.1,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.emeraldPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      title: Text(
                        item.$3.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        item.$3.description,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => setState(() => _selectedDate = item.$1),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  HijriDate _resolveHijri(DateTime dt, AppStateProvider state) {
    final iso = MalaysiaTime.formatIsoDate(dt);
    final cached = state.cachedDaysByIso[iso];
    final official = HijriHelper.parseJakimHijri(cached?.hijri);
    if (official != null) return official;
    return HijriHelper.fromGregorianFallback(dt);
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;
  final bool isFriday;

  const _WeekdayLabel(this.text, {this.isFriday = false});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isFriday ? AppTheme.emeraldPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CompactPrayerGrid extends StatelessWidget {
  final DailyPrayerTime prayer;

  const _CompactPrayerGrid({required this.prayer});

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Imsak', prayer.imsak, true),
      ('Subuh', prayer.fajr, true),
      ('Zohor', prayer.dhuhr, false),
      ('Asar', prayer.asr, false),
      ('Maghrib / Berbuka', prayer.maghrib, true),
      ('Isyak', prayer.isha, false),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.95,
      ),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final (label, dt, isFasting) = items[idx];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isFasting ? AppTheme.goldSoft : AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isFasting
                        ? const Color(0xFF9A6700)
                        : AppTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                MalaysiaTime.formatTime12h(dt),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
