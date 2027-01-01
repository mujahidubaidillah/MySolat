import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../providers/app_state_provider.dart';

/// Skrin Kompas Kiblat berketepatan tinggi menggunakan sensor magnetometer
/// telefon, kiraan Great-Circle ke Kaabah, serta rujukan bearing rasmi JAKIM.
class QiblaCompassScreen extends StatefulWidget {
  const QiblaCompassScreen({super.key});

  @override
  State<QiblaCompassScreen> createState() => _QiblaCompassScreenState();
}

class _QiblaCompassScreenState extends State<QiblaCompassScreen> {
  StreamSubscription<CompassEvent>? _compassSub;
  double? _heading;
  double? _accuracy;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    try {
      _compassSub = FlutterCompass.events?.listen((event) {
        if (!mounted) return;
        setState(() {
          _heading = event.heading;
          _accuracy = event.accuracy;
        });
      });
    } catch (_) {
      // Sensor kompas mungkin tidak tersedia pada emulator / desktop
    }
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final qiblaBearing = state.qiblaBearingDegrees;
    final distanceKm = state.distanceToKaabahKm;
    final jakimBearing = state.todayPrayer?.bearing;

    final currentHeading = _heading ?? 0.0;
    final hasSensor = _heading != null;

    // Sudut relatif anak panah Kiblat berbanding arah hadapan telefon
    final relativeAngle = ((qiblaBearing - currentHeading) + 360) % 360;
    final delta = relativeAngle > 180 ? relativeAngle - 360 : relativeAngle;
    final isAligned = hasSensor && delta.abs() <= 3.0;

    if (isAligned && !_wasAligned) {
      _wasAligned = true;
      HapticFeedback.mediumImpact();
    } else if (!isAligned) {
      _wasAligned = false;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kompas Kiblat'),
        actions: [
          IconButton(
            tooltip: 'Kemas Kini GPS',
            onPressed: state.isDetectingGps
                ? null
                : () => state.detectLocationAndSync(),
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          children: [
            // Kad Status Lokasi & Arah
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.emeraldSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.mosque_rounded,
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
                              fontSize: 14.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'GPS: ${state.latitude.toStringAsFixed(4)}° N, ${state.longitude.toStringAsFixed(4)}° E',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.goldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${qiblaBearing.toStringAsFixed(1)}°',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Color(0xFF9A6700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Status Penjajaran Kiblat
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isAligned
                    ? AppTheme.emeraldDeep
                    : (hasSensor ? AppTheme.emeraldSoft : AppTheme.goldSoft),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isAligned
                        ? Icons.check_circle_rounded
                        : (hasSensor
                            ? Icons.explore_rounded
                            : Icons.sensors_off_rounded),
                    size: 18,
                    color: isAligned
                        ? const Color(0xFFFDE68A)
                        : (hasSensor
                            ? AppTheme.emeraldDeep
                            : const Color(0xFF9A6700)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isAligned
                          ? 'Tepat Menghadap Arah Kiblat!'
                          : (hasSensor
                              ? (delta > 0
                                  ? 'Pusing ke KANAN ${delta.abs().toStringAsFixed(0)}°'
                                  : 'Pusing ke KIRI ${delta.abs().toStringAsFixed(0)}°')
                              : 'Sensor kompas tidak dikesan (Bearing Statik)'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isAligned
                            ? Colors.white
                            : (hasSensor
                                ? AppTheme.emeraldDeep
                                : const Color(0xFF9A6700)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Dial Kompas Tersuai
            SizedBox(
              width: 290,
              height: 290,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Penanda atas tetap (arah hadapan telefon)
                  Positioned(
                    top: 0,
                    child: Container(
                      width: 6,
                      height: 18,
                      decoration: BoxDecoration(
                        color: isAligned
                            ? AppTheme.emeraldAccent
                            : AppTheme.goldWarm,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  // Dial Utara/Selatan/Timur/Barat berputar ikut heading
                  Transform.rotate(
                    angle: -currentHeading * (math.pi / 180),
                    child: CustomPaint(
                      size: const Size(268, 268),
                      painter: _CompassDialPainter(
                        qiblaBearing: qiblaBearing,
                        isAligned: isAligned,
                      ),
                    ),
                  ),
                  // Bulatan tengah
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isAligned
                          ? AppTheme.emeraldDeep
                          : Colors.white,
                      border: Border.all(
                        color: isAligned
                            ? AppTheme.emeraldAccent
                            : AppTheme.emeraldPrimary,
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.crop_square_rounded,
                          size: 20,
                          color: isAligned
                              ? const Color(0xFFFDE68A)
                              : AppTheme.emeraldDeep,
                        ),
                        Text(
                          hasSensor
                              ? '${currentHeading.round()}°'
                              : '${qiblaBearing.round()}°',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isAligned
                                ? Colors.white
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Maklumat Ketepatan Kiblat & Rujukan JAKIM
            Row(
              children: [
                Expanded(
                  child: _InfoStatBox(
                    title: 'Bearing Kiblat (GPS)',
                    value: '${qiblaBearing.toStringAsFixed(2)}°',
                    subtitle: 'Barat Laut (Dari Utara)',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _InfoStatBox(
                    title: 'Jarak ke Kaabah',
                    value: '${distanceKm.round()} km',
                    subtitle: 'Masjidil Haram, Makkah',
                  ),
                ),
              ],
            ),
            if (jakimBearing != null) ...[
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: AppTheme.emeraldPrimary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Bearing Rasmi Zon JAKIM (${state.activeZone.code}): $jakimBearing',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE3ECE8)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.tips_and_updates_outlined,
                    color: AppTheme.goldWarm,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tip Kalibrasi: Letakkan telefon secara rata dan jauhkan daripada sarung bermagnet atau objek logam. Gerakkan telefon membentuk angka 8 sekiranya jarum tidak stabil.${_accuracy != null ? ' (Ketepatan sensor: ${_accuracy!.toStringAsFixed(0)}°)' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoStatBox extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;

  const _InfoStatBox({
    required this.title,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.emeraldDeep,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  final double qiblaBearing;
  final bool isAligned;

  const _CompassDialPainter({
    required this.qiblaBearing,
    required this.isAligned,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;

    // Latar bulatan kompas
    final bgPaint = Paint()..color = Colors.white;
    final borderPaint = Paint()
      ..color = isAligned ? AppTheme.emeraldAccent : const Color(0xFFD5E3DD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isAligned ? 4 : 2;

    canvas.drawCircle(center, radius, bgPaint);
    canvas.drawCircle(center, radius, borderPaint);

    // Garisan senggatan darjah (setiap 10°)
    for (int deg = 0; deg < 360; deg += 10) {
      final isMajor = deg % 90 == 0;
      final isMid = deg % 30 == 0;
      final rad = (deg - 90) * math.pi / 180;
      final outer = Offset(
        center.dx + (radius - 6) * math.cos(rad),
        center.dy + (radius - 6) * math.sin(rad),
      );
      final innerLen = isMajor ? 16.0 : (isMid ? 11.0 : 6.0);
      final inner = Offset(
        center.dx + (radius - 6 - innerLen) * math.cos(rad),
        center.dy + (radius - 6 - innerLen) * math.sin(rad),
      );

      final tickPaint = Paint()
        ..color = deg == 0
            ? AppTheme.dangerRed
            : (isMajor ? AppTheme.emeraldDeep : Colors.grey.shade400)
        ..strokeWidth = isMajor ? 2.5 : 1.2;
      canvas.drawLine(inner, outer, tickPaint);
    }

    // Label arah mata angin (U, T, S, B)
    final directions = {
      0: ('U', AppTheme.dangerRed),
      90: ('T', AppTheme.textSecondary),
      180: ('S', AppTheme.textSecondary),
      270: ('B', AppTheme.textSecondary),
    };
    directions.forEach((deg, info) {
      final rad = (deg - 90) * math.pi / 180;
      final pos = Offset(
        center.dx + (radius - 34) * math.cos(rad),
        center.dy + (radius - 34) * math.sin(rad),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: info.$1,
          style: TextStyle(
            color: info.$2,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    });

    // Anak panah arah Kiblat (Kaabah)
    final qiblaRad = (qiblaBearing - 90) * math.pi / 180;
    final tip = Offset(
      center.dx + (radius - 14) * math.cos(qiblaRad),
      center.dy + (radius - 14) * math.sin(qiblaRad),
    );
    final baseLeft = Offset(
      center.dx + 38 * math.cos(qiblaRad - 0.16),
      center.dy + 38 * math.sin(qiblaRad - 0.16),
    );
    final baseRight = Offset(
      center.dx + 38 * math.cos(qiblaRad + 0.16),
      center.dy + 38 * math.sin(qiblaRad + 0.16),
    );

    final pointerPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(baseLeft.dx, baseLeft.dy)
      ..lineTo(baseRight.dx, baseRight.dy)
      ..close();

    final pointerPaint = Paint()
      ..color = isAligned ? AppTheme.emeraldAccent : AppTheme.goldWarm
      ..style = PaintingStyle.fill;
    canvas.drawPath(pointerPath, pointerPaint);

    // Garis panduan emas ke arah Kiblat
    final linePaint = Paint()
      ..color = (isAligned ? AppTheme.emeraldAccent : AppTheme.goldWarm)
          .withValues(alpha: 0.35)
      ..strokeWidth = 2;
    canvas.drawLine(center, tip, linePaint);
  }

  @override
  bool shouldRepaint(covariant _CompassDialPainter oldDelegate) {
    return oldDelegate.qiblaBearing != qiblaBearing ||
        oldDelegate.isAligned != isAligned;
  }
}
