import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../providers/app_state_provider.dart';
import '../services/audio_control_service.dart';
import '../widgets/islamic_malay_pattern.dart';

/// Skrin Kompas Kiblat MySolat bercorak Islamik & Melayu tradisional:
/// - Lambang Kaabah (Kiub Hitam + Kiswah Emas) tepat pada arah bearing Kiblat
/// - Apabila arah tepat menghadap Kiblat (±3.5°), lambang Kaabah & bingkai kompas
///   akan MENYALA (glowing pulse) serta telefon BERGETAR (vibrate).
class QiblaCompassScreen extends StatefulWidget {
  const QiblaCompassScreen({super.key});

  @override
  State<QiblaCompassScreen> createState() => _QiblaCompassScreenState();
}

class _QiblaCompassScreenState extends State<QiblaCompassScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription<CompassEvent>? _compassSub;
  late final AnimationController _glowCtrl;
  double? _heading;
  double? _accuracy;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    try {
      _compassSub = FlutterCompass.events?.listen((event) {
        if (!mounted) return;
        setState(() {
          _heading = event.heading;
          _accuracy = event.accuracy;
        });
      });
    } catch (_) {
      // Sensor kompas mungkin tidak tersedia pada emulator / persekitaran ujian
    }
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    _glowCtrl.dispose();
    super.dispose();
  }

  void _triggerAlignedVibration() {
    HapticFeedback.heavyImpact();
    AudioControlService.vibrateOnce();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final qiblaBearing = state.qiblaBearingDegrees;
    final distanceKm = state.distanceToKaabahKm;
    final jakimBearing = state.todayPrayer?.bearing;

    final currentHeading = _heading ?? 0.0;
    final hasSensor = _heading != null;

    // Sudut relatif arah Kiblat berbanding bahagian atas telefon
    final relativeAngle = ((qiblaBearing - currentHeading) + 360) % 360;
    final delta = relativeAngle > 180 ? relativeAngle - 360 : relativeAngle;
    final isAligned = hasSensor && delta.abs() <= 3.5;

    if (isAligned && !_wasAligned) {
      _wasAligned = true;
      _triggerAlignedVibration();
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
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          children: [
            // Kad Lokasi & Bearing
            Card(
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: IslamicMalayPatternOverlay(
                      color: AppTheme.emeraldPrimary,
                      opacity: 0.045,
                      tileSize: 54,
                    ),
                  ),
                  Padding(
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
                            border: Border.all(
                              color: AppTheme.goldWarm.withValues(alpha: 0.4),
                            ),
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
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Status Penjajaran Kiblat (Menyala Zamrud-Emas apabila tepat!)
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: isAligned
                    ? const LinearGradient(
                        colors: [AppTheme.emeraldDeep, Color(0xFF0D8A66)],
                      )
                    : null,
                color: isAligned
                    ? null
                    : (hasSensor ? AppTheme.emeraldSoft : AppTheme.goldSoft),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isAligned
                      ? const Color(0xFFFCD34D)
                      : Colors.transparent,
                  width: 1.5,
                ),
                boxShadow: isAligned
                    ? [
                        BoxShadow(
                          color: AppTheme.emeraldAccent.withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isAligned
                        ? Icons.auto_awesome_rounded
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
                          ? 'Tepat Menghadap Kaabah (Kiblat)!'
                          : (hasSensor
                              ? (delta > 0
                                  ? 'Pusing ke KANAN ${delta.abs().toStringAsFixed(0)}° ke lambang Kaabah'
                                  : 'Pusing ke KIRI ${delta.abs().toStringAsFixed(0)}° ke lambang Kaabah')
                              : 'Sensor kompas tidak dikesan (Bearing Statik)'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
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
            const SizedBox(height: 18),

            // Ruang Kompas Islamik-Melayu + Lambang Kaabah Menyala
            AnimatedBuilder(
              animation: _glowCtrl,
              builder: (context, _) {
                final pulse = isAligned ? _glowCtrl.value : 0.0;
                return Container(
                  width: 314,
                  height: 314,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isAligned
                          ? const [Color(0xFF065F46), Color(0xFF043B2C)]
                          : const [Color(0xFF0A4D3C), Color(0xFF062E24)],
                    ),
                    border: Border.all(
                      color: isAligned
                          ? Color.lerp(
                              const Color(0xFFFCD34D),
                              const Color(0xFF34D399),
                              pulse,
                            )!
                          : AppTheme.goldWarm.withValues(alpha: 0.7),
                      width: isAligned ? 3.5 : 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isAligned
                            ? const Color(0xFFFCD34D)
                                .withValues(alpha: 0.35 + pulse * 0.25)
                            : Colors.black.withValues(alpha: 0.14),
                        blurRadius: isAligned ? 26 + pulse * 10 : 18,
                        spreadRadius: isAligned ? 3 : 0,
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Penunjuk sasaran atas tetap (bentuk bucu kubah emas)
                      Positioned(
                        top: 4,
                        child: CustomPaint(
                          size: const Size(22, 16),
                          painter: _TopNotchPainter(isAligned: isAligned),
                        ),
                      ),
                      // Dial kompas berputar mengikut sensor magnetometer
                      Transform.rotate(
                        angle: -currentHeading * (math.pi / 180),
                        child: CustomPaint(
                          size: const Size(288, 288),
                          painter: _IslamicKaabahCompassPainter(
                            qiblaBearing: qiblaBearing,
                            isAligned: isAligned,
                            glowPulse: pulse,
                          ),
                        ),
                      ),
                      // Pusat Kompas (memaparkan arah sudut semasa & status tepat)
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isAligned
                                ? const [Color(0xFF059669), Color(0xFF064E3B)]
                                : const [Colors.white, Color(0xFFF1F7F4)],
                          ),
                          border: Border.all(
                            color: isAligned
                                ? const Color(0xFFFDE68A)
                                : AppTheme.goldWarm,
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isAligned
                                  ? Icons.check_circle_rounded
                                  : Icons.navigation_rounded,
                              size: 18,
                              color: isAligned
                                  ? const Color(0xFFFDE68A)
                                  : AppTheme.emeraldDeep,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              hasSensor
                                  ? '${currentHeading.round()}°'
                                  : '${qiblaBearing.round()}°',
                              style: TextStyle(
                                fontSize: 13,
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
                );
              },
            ),
            const SizedBox(height: 20),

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
                      'Pusingkan telefon secara rata sehingga lambang Kaabah bertemu penunjuk emas di bahagian atas — lambang Kaabah akan menyala dan telefon bergetar apabila arah tepat. Gerakkan membentuk angka 8 jika perlu kalibrasi.${_accuracy != null ? ' (Ketepatan: ${_accuracy!.toStringAsFixed(0)}°)' : ''}',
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

class _TopNotchPainter extends CustomPainter {
  final bool isAligned;

  const _TopNotchPainter({required this.isAligned});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 2)
      ..lineTo(size.width, 2)
      ..close();
    final paint = Paint()
      ..color = isAligned ? const Color(0xFF34D399) : const Color(0xFFFCD34D)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TopNotchPainter oldDelegate) =>
      oldDelegate.isAligned != isAligned;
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

/// Painter dial kompas bercorak bintang 8-bucu Islamik & motif Melayu,
/// lengkap dengan Lambang Kaabah (Kiub Hitam + Jalur Kiswah Emas) pada arah Kiblat
/// yang menyala (glowing) apabila arah tepat menghadap Kiblat.
class _IslamicKaabahCompassPainter extends CustomPainter {
  final double qiblaBearing;
  final bool isAligned;
  final double glowPulse;

  const _IslamicKaabahCompassPainter({
    required this.qiblaBearing,
    required this.isAligned,
    required this.glowPulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;

    // 1. Latar dial dalaman (cerah hangat supaya lambang Kaabah & penunjuk amat jelas)
    final dialBg = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFFAFDFB), Color(0xFFEAF3EE)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, dialBg);

    // 2. Corak Bintang 8-Bucu Islamik (Rub el Hizb) & motif Songket Melayu samar di tengah dial
    final ornamentPaint = Paint()
      ..color = AppTheme.goldWarm.withValues(alpha: isAligned ? 0.28 : 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    _drawEightPointStar(canvas, center, radius * 0.62, ornamentPaint);
    _drawEightPointStar(canvas, center, radius * 0.45, ornamentPaint);

    // Bulatan panduan dalam
    canvas.drawCircle(
      center,
      radius * 0.74,
      Paint()
        ..color = AppTheme.emeraldPrimary.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 3. Garisan senggatan darjah (setiap 5° / 15° / 90°)
    for (int deg = 0; deg < 360; deg += 5) {
      final isCardinal = deg % 90 == 0;
      final isMajor = deg % 30 == 0;
      final rad = (deg - 90) * math.pi / 180;
      final outer = Offset(
        center.dx + (radius - 3) * math.cos(rad),
        center.dy + (radius - 3) * math.sin(rad),
      );
      final len = isCardinal ? 14.0 : (isMajor ? 9.5 : 4.5);
      final inner = Offset(
        center.dx + (radius - 3 - len) * math.cos(rad),
        center.dy + (radius - 3 - len) * math.sin(rad),
      );
      final tickPaint = Paint()
        ..color = deg == 0
            ? AppTheme.dangerRed
            : (isCardinal
                ? AppTheme.emeraldDeep
                : (isMajor ? AppTheme.goldWarm : Colors.grey.shade400))
        ..strokeWidth = isCardinal ? 2.4 : (isMajor ? 1.5 : 0.9);
      canvas.drawLine(inner, outer, tickPaint);
    }

    // 4. Label arah mata angin Melayu (U, T, S, B)
    final directions = {
      0: ('U', AppTheme.dangerRed),
      90: ('T', AppTheme.emeraldDeep),
      180: ('S', AppTheme.emeraldDeep),
      270: ('B', AppTheme.emeraldDeep),
    };
    directions.forEach((deg, info) {
      final rad = (deg - 90) * math.pi / 180;
      final pos = Offset(
        center.dx + (radius - 28) * math.cos(rad),
        center.dy + (radius - 28) * math.sin(rad),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: info.$1,
          style: TextStyle(
            color: info.$2,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    });

    // 5. Jarum panduan ke arah Kaabah (Kiblat)
    final qiblaRad = (qiblaBearing - 90) * math.pi / 180;
    final kaabahCenter = Offset(
      center.dx + (radius - 2) * math.cos(qiblaRad),
      center.dy + (radius - 2) * math.sin(qiblaRad),
    );
    final needleTip = Offset(
      center.dx + (radius - 24) * math.cos(qiblaRad),
      center.dy + (radius - 24) * math.sin(qiblaRad),
    );
    final baseL = Offset(
      center.dx + 40 * math.cos(qiblaRad - 0.14),
      center.dy + 40 * math.sin(qiblaRad - 0.14),
    );
    final baseR = Offset(
      center.dx + 40 * math.cos(qiblaRad + 0.14),
      center.dy + 40 * math.sin(qiblaRad + 0.14),
    );

    final needlePath = Path()
      ..moveTo(needleTip.dx, needleTip.dy)
      ..lineTo(baseL.dx, baseL.dy)
      ..lineTo(baseR.dx, baseR.dy)
      ..close();

    canvas.drawPath(
      needlePath,
      Paint()
        ..color = isAligned ? const Color(0xFF10B981) : AppTheme.goldWarm
        ..style = PaintingStyle.fill,
    );

    // 6. LAMBANG KAABAH di tepat bearing Kiblat (MENYALA bila isAligned == true!)
    if (isAligned) {
      // Halo cahaya menyala emas-zamrud berdenyut lembut
      final haloRadius = 24.0 + glowPulse * 8.0;
      final haloPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE68A).withValues(alpha: 0.95),
            const Color(0xFF34D399).withValues(alpha: 0.55),
            const Color(0xFF34D399).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: kaabahCenter, radius: haloRadius));
      canvas.drawCircle(kaabahCenter, haloRadius, haloPaint);
    }

    // Lencana bulatan di belakang Kaabah
    canvas.drawCircle(
      kaabahCenter,
      16.5,
      Paint()
        ..color = isAligned ? const Color(0xFFFDE68A) : AppTheme.emeraldDeep
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      kaabahCenter,
      16.5,
      Paint()
        ..color = isAligned ? const Color(0xFF10B981) : const Color(0xFFFCD34D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Lukis ikon Kaabah (kiub hitam + jalur Kiswah emas + pintu emas) sentiasa tegak relatif kepada paksi Kiblat
    canvas.save();
    canvas.translate(kaabahCenter.dx, kaabahCenter.dy);
    canvas.rotate(qiblaBearing * math.pi / 180);

    // Badan kiub Kaabah (hitam pekat)
    final kaabahRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-9.5, -9.5, 19, 19),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(
      kaabahRect,
      Paint()..color = const Color(0xFF141414),
    );

    // Jalur Kiswah emas di bahagian atas Kaabah
    canvas.drawRect(
      const Rect.fromLTWH(-9.5, -5.5, 19, 2.8),
      Paint()
        ..color = isAligned
            ? const Color(0xFFFFE57F)
            : const Color(0xFFEAB308),
    );

    // Pintu Kaabah (Multazam emas)
    canvas.drawRect(
      const Rect.fromLTWH(2.0, -0.5, 3.8, 6.2),
      Paint()
        ..color = isAligned
            ? const Color(0xFFFFE57F)
            : const Color(0xFFD4A017),
    );

    // Garis sempadan emas halus kiub Kaabah
    canvas.drawRRect(
      kaabahRect,
      Paint()
        ..color = const Color(0xFFFDE68A).withValues(alpha: isAligned ? 1.0 : 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    canvas.restore();
  }

  void _drawEightPointStar(
    Canvas canvas,
    Offset center,
    double r,
    Paint paint,
  ) {
    final p1 = Path();
    final p2 = Path();
    for (int i = 0; i < 4; i++) {
      final a1 = (i * 90) * math.pi / 180;
      final a2 = (i * 90 + 45) * math.pi / 180;
      final pt1 = Offset(center.dx + r * math.cos(a1), center.dy + r * math.sin(a1));
      final pt2 = Offset(center.dx + r * math.cos(a2), center.dy + r * math.sin(a2));
      if (i == 0) {
        p1.moveTo(pt1.dx, pt1.dy);
        p2.moveTo(pt2.dx, pt2.dy);
      } else {
        p1.lineTo(pt1.dx, pt1.dy);
        p2.lineTo(pt2.dx, pt2.dy);
      }
    }
    p1.close();
    p2.close();
    canvas.drawPath(p1, paint);
    canvas.drawPath(p2, paint);
  }

  @override
  bool shouldRepaint(covariant _IslamicKaabahCompassPainter oldDelegate) {
    return oldDelegate.qiblaBearing != qiblaBearing ||
        oldDelegate.isAligned != isAligned ||
        oldDelegate.glowPulse != glowPulse;
  }
}
