import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:noor_solat/core/utils/hijri_helper.dart';
import 'package:noor_solat/core/utils/malaysia_time.dart';
import 'package:noor_solat/data/doa_repository.dart';
import 'package:noor_solat/main.dart';
import 'package:noor_solat/models/daily_prayer_time.dart';
import 'package:noor_solat/models/doa_item.dart';
import 'package:noor_solat/models/fasting_info.dart';
import 'package:noor_solat/models/jakim_zone.dart';
import 'package:noor_solat/providers/app_state_provider.dart';
import 'package:noor_solat/services/azan_notification_service.dart';
import 'package:noor_solat/services/home_widget_service.dart';
import 'package:noor_solat/services/jakim_api_service.dart';
import 'package:noor_solat/services/location_zone_service.dart';
import 'package:noor_solat/services/prayer_cache_db.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  GoogleFonts.config.allowRuntimeFetching = false;

  group('JAKIM Prayer Time & Fasting Engine', () {
    final sampleJakimJson = <String, dynamic>{
      'hijri': '1448-07-22',
      'date': '01-Jan-2027',
      'day': 'Friday',
      'imsak': '05:54:00',
      'fajr': '06:04:00',
      'syuruk': '07:17:00',
      'dhuha': '07:42:00',
      'dhuhr': '13:19:00',
      'asr': '16:42:00',
      'maghrib': '19:16:00',
      'isha': '20:31:00',
    };

    test('parses official JAKIM e-Solat JSON accurately', () {
      final prayer = DailyPrayerTime.fromJakimJson(
        sampleJakimJson,
        zone: 'WLY01',
        bearing: '292° 31′ 16″',
        syncedAt: DateTime(2027, 1, 1, 14, 0),
      );

      expect(prayer.zone, 'WLY01');
      expect(prayer.dateIso, '2027-01-01');
      expect(prayer.hijri, '1448-07-22');
      expect(prayer.imsak, DateTime(2027, 1, 1, 5, 54));
      expect(prayer.fajr, DateTime(2027, 1, 1, 6, 4));
      expect(prayer.maghrib, DateTime(2027, 1, 1, 19, 16));
      expect(prayer.fastingDuration, const Duration(hours: 13, minutes: 12));
    });

    test('parses WaktuSolat v2 mirror timestamps in Malaysia UTC+8', () {
      final mirrorItem = <String, dynamic>{
        'day': 1,
        'hijri': '1448-07-22',
        'imsak': 1798754040,
        'fajr': 1798754640,
        'syuruk': 1798759020,
        'dhuha': 1798760520,
        'dhuhr': 1798780740,
        'asr': 1798792920,
        'maghrib': 1798802160,
        'isha': 1798806660,
      };
      final prayer = DailyPrayerTime.fromWaktuSolatV2Json(
        mirrorItem,
        zone: 'WLY01',
        year: 2027,
        monthNumber: 1,
        syncedAt: DateTime(2027, 1, 1, 14, 0),
      );

      expect(prayer.imsak, DateTime(2027, 1, 1, 5, 54));
      expect(prayer.fajr, DateTime(2027, 1, 1, 6, 4));
      expect(prayer.maghrib, DateTime(2027, 1, 1, 19, 16));
      expect(prayer.isha, DateTime(2027, 1, 1, 20, 31));
    });

    test('computes FastingInfo phases accurately across the day', () {
      final today = DailyPrayerTime.fromJakimJson(
        sampleJakimJson,
        zone: 'WLY01',
        syncedAt: DateTime(2027, 1, 1, 5, 0),
      );

      // 1. Sebelum Imsak (05:30)
      final sahurPhase = FastingInfo.fromPrayerTimes(
        today: today,
        now: DateTime(2027, 1, 1, 5, 30),
        sahurLeadMinutes: 30,
      );
      expect(sahurPhase.currentPhase, FastingPhase.masaSahur);
      expect(sahurPhase.sahurReminderTime, DateTime(2027, 1, 1, 5, 24));
      expect(sahurPhase.countdownToNextMilestone, const Duration(minutes: 24));

      // 2. Waktu Imsak (05:58)
      final imsakPhase = FastingInfo.fromPrayerTimes(
        today: today,
        now: DateTime(2027, 1, 1, 5, 58),
      );
      expect(imsakPhase.currentPhase, FastingPhase.waktuImsak);
      expect(imsakPhase.countdownToNextMilestone, const Duration(minutes: 6));

      // 3. Sedang Berpuasa (12:40)
      final fastingPhase = FastingInfo.fromPrayerTimes(
        today: today,
        now: DateTime(2027, 1, 1, 12, 40),
      );
      expect(fastingPhase.currentPhase, FastingPhase.sedangBerpuasa);
      expect(fastingPhase.daylightProgress, greaterThan(0.45));
      expect(fastingPhase.daylightProgress, lessThan(0.55));
      expect(
        fastingPhase.countdownToNextMilestone,
        const Duration(hours: 6, minutes: 36),
      );

      // 4. Selepas Berbuka (20:00)
      final afterIftar = FastingInfo.fromPrayerTimes(
        today: today,
        now: DateTime(2027, 1, 1, 20, 0),
      );
      expect(afterIftar.currentPhase, FastingPhase.selepasBerbuka);
      expect(afterIftar.daylightProgress, 1.0);
    });
  });

  group('JakimApiService Primary + Mirror Fallback + GPS Zone Lookup', () {
    test('uses direct JAKIM e-Solat first and decodes HTML bearing', () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'www.e-solat.gov.my') {
          return http.Response(
            jsonEncode({
              'status': 'OK!',
              'zone': 'WLY01',
              'bearing': '292&#176; 31&#8242; 16&#8243;',
              'prayerTime': [
                {
                  'hijri': '1448-07-22',
                  'date': '01-Jan-2027',
                  'day': 'Friday',
                  'imsak': '05:54:00',
                  'fajr': '06:04:00',
                  'syuruk': '07:17:00',
                  'dhuha': '07:42:00',
                  'dhuhr': '13:19:00',
                  'asr': '16:42:00',
                  'maghrib': '19:16:00',
                  'isha': '20:31:00',
                }
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final api = JakimApiService(client: mockClient);
      final res = await api.fetchMonthlyPrayerTimes(zone: 'WLY01');
      expect(res.source, 'JAKIM e-Solat (Rasmi)');
      expect(res.bearing, '292° 31′ 16″');
      expect(res.days.length, 1);
      expect(res.days.first.maghrib, DateTime(2027, 1, 1, 19, 16));
    });

    test('falls back automatically to WaktuSolat mirror when JAKIM is unavailable',
        () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'www.e-solat.gov.my') {
          return http.Response('Service Unavailable', 503);
        }
        if (request.url.host == 'api.waktusolat.app' &&
            request.url.path.startsWith('/v2/solat/')) {
          return http.Response(
            jsonEncode({
              'zone': 'WLY01',
              'year': 2027,
              'month': 'JAN',
              'month_number': 1,
              'prayers': [
                {
                  'day': 1,
                  'hijri': '1448-07-22',
                  'imsak': 1798754040,
                  'fajr': 1798754640,
                  'syuruk': 1798759020,
                  'dhuha': 1798760520,
                  'dhuhr': 1798780740,
                  'asr': 1798792920,
                  'maghrib': 1798802160,
                  'isha': 1798806660,
                }
              ],
            }),
            200,
          );
        }
        if (request.url.host == 'api.waktusolat.app' &&
            request.url.path.startsWith('/zones/')) {
          return http.Response(
            jsonEncode({
              'zone': 'WLY01',
              'state': 'KUL',
              'district': 'W.P. Kuala Lumpur',
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final api = JakimApiService(client: mockClient);
      final zoneRes = await api.lookupZoneByGps(3.1390, 101.6869);
      expect(zoneRes?.zoneCode, 'WLY01');

      final prayerRes = await api.fetchMonthlyPrayerTimes(zone: 'WLY01');
      expect(prayerRes.source, 'WaktuSolat API (Data JAKIM)');
      expect(prayerRes.days.first.imsak, DateTime(2027, 1, 1, 5, 54));
    });
  });

  group('Hijri Calendar & Fasting Classification', () {
    test('classifies Ramadhan, Haram days, Arafah, Ayyamul Bidh, and Isnin/Khamis', () {
      final ramadhan = const HijriDate(year: 1448, month: 9, day: 5);
      expect(
        HijriHelper.classifyFastingDay(ramadhan, DateTime(2027, 2, 12)).category,
        FastingDayCategory.wajibRamadhan,
      );

      final aidilfitri = const HijriDate(year: 1448, month: 10, day: 1);
      final aidilfitriClass =
          HijriHelper.classifyFastingDay(aidilfitri, DateTime(2027, 3, 10));
      expect(aidilfitriClass.isForbidden, isTrue);

      final tasyrik = const HijriDate(year: 1448, month: 12, day: 12);
      expect(
        HijriHelper.classifyFastingDay(tasyrik, DateTime(2027, 5, 19)).isForbidden,
        isTrue,
      );

      final arafah = const HijriDate(year: 1448, month: 12, day: 9);
      expect(
        HijriHelper.classifyFastingDay(arafah, DateTime(2027, 5, 16)).category,
        FastingDayCategory.sunatKhas,
      );

      final ayyamulBidh = const HijriDate(year: 1448, month: 7, day: 14);
      expect(
        HijriHelper.classifyFastingDay(ayyamulBidh, DateTime(2026, 12, 24)).category,
        FastingDayCategory.ayyamulBidh,
      );

      final mondayNormal = const HijriDate(year: 1448, month: 7, day: 18);
      expect(
        HijriHelper.classifyFastingDay(mondayNormal, DateTime(2026, 12, 28)).category,
        FastingDayCategory.sunatIsninKhamis,
      );
    });
  });

  group('Qibla Bearing & Offline Zone Matching', () {
    test('calculates accurate Qibla bearing for Kuala Lumpur matching JAKIM', () {
      final bearing = LocationZoneService.calculateQiblaBearing(3.1390, 101.6869);
      final distance =
          LocationZoneService.calculateDistanceToKaabahKm(3.1390, 101.6869);

      expect(bearing, closeTo(292.5, 0.3));
      expect(distance, closeTo(6975, 40));
    });

    test('matches offline place names to correct JAKIM zones', () {
      const sampleZones = [
        JakimZone(
          code: 'WLY01',
          negeri: 'Wilayah Persekutuan',
          daerah: 'Kuala Lumpur, Putrajaya',
        ),
        JakimZone(
          code: 'SGR01',
          negeri: 'Selangor',
          daerah: 'Gombak, Petaling, Sepang, Hulu Langat, Hulu Selangor, S.Alam',
        ),
        JakimZone(
          code: 'JHR02',
          negeri: 'Johor',
          daerah: 'Johor Bahru, Kota Tinggi, Mersing, Kulai',
        ),
      ];

      expect(
        LocationZoneService.matchZoneByPlaceNames(
          zones: sampleZones,
          stateName: 'Selangor',
          districtName: 'Petaling Jaya',
        )?.code,
        'SGR01',
      );
      expect(
        LocationZoneService.matchZoneByPlaceNames(
          zones: sampleZones,
          stateName: 'Kuala Lumpur',
          districtName: 'Cheras',
        )?.code,
        'WLY01',
      );
      expect(
        LocationZoneService.matchZoneByPlaceNames(
          zones: sampleZones,
          stateName: 'Johor',
          districtName: 'Johor Bahru',
        )?.code,
        'JHR02',
      );
    });
  });

  group('SQLite PrayerCacheDb & Doa Repository', () {
    test('stores and retrieves daily JAKIM schedules and sync freshness', () async {
      final db = PrayerCacheDb(customPath: inMemoryDatabasePath);
      final day = DailyPrayerTime(
        zone: 'WLY01',
        dateIso: '2027-01-01',
        hijri: '1448-07-22',
        dayName: 'Jumaat',
        imsak: DateTime(2027, 1, 1, 5, 54),
        fajr: DateTime(2027, 1, 1, 6, 4),
        syuruk: DateTime(2027, 1, 1, 7, 17),
        dhuha: DateTime(2027, 1, 1, 7, 42),
        dhuhr: DateTime(2027, 1, 1, 13, 19),
        asr: DateTime(2027, 1, 1, 16, 42),
        maghrib: DateTime(2027, 1, 1, 19, 16),
        isha: DateTime(2027, 1, 1, 20, 31),
        bearing: '292° 31′ 16″',
        source: 'JAKIM e-Solat (Rasmi)',
        syncedAt: DateTime(2027, 1, 1, 6, 0),
      );

      await db.upsertMonthlyTimes(
        zone: 'WLY01',
        yearMonth: '2027-01',
        days: [day],
        syncedDateIso: '2027-01-01',
        syncedAt: DateTime(2027, 1, 1, 6, 0),
        source: 'JAKIM e-Solat (Rasmi)',
      );

      final loaded = await db.getPrayerTime('WLY01', '2027-01-01');
      expect(loaded, isNotNull);
      expect(loaded!.maghrib, DateTime(2027, 1, 1, 19, 16));
      expect(await db.isSyncedToday('WLY01', '2027-01', '2027-01-01'), isTrue);
      expect(await db.isSyncedToday('WLY01', '2027-01', '2027-01-02'), isFalse);

      await db.close();
    });

    test('contains fasting and daily duas with Arabic, Rumi, and Malay translation', () {
      final fastingDuas = DoaRepository.allDuas
          .where((d) => d.category == DoaCategory.puasa)
          .toList();
      expect(fastingDuas.length, greaterThanOrEqualTo(4));
      for (final d in DoaRepository.allDuas) {
        expect(d.arabic.trim(), isNotEmpty);
        expect(d.rumi.trim(), isNotEmpty);
        expect(d.translation.trim(), isNotEmpty);
      }
      final day1Morning = DoaRepository.doaOfTheDay(DateTime(2027, 1, 1, 6, 0));
      final day1Night = DoaRepository.doaOfTheDay(DateTime(2027, 1, 1, 22, 0));
      final day2 = DoaRepository.doaOfTheDay(DateTime(2027, 1, 2, 6, 0));
      expect(day1Morning.id, day1Night.id);
      expect(day1Morning.id, isNot(day2.id));
    });
    test('maps custom Azan audio files accurately for Android and iOS', () {
      final makkahSettings = NotificationSettings.defaults();
      final subuhDetails = AzanNotificationService.buildNotificationDetails(
        slot: AlertSlot.fajr,
        mode: AlertSoundMode.azan,
        settings: makkahSettings,
      );
      expect(subuhDetails.android?.sound?.sound, 'azan_subuh');
      expect(subuhDetails.iOS?.sound, 'azan_subuh.caf');

      final zohorDetails = AzanNotificationService.buildNotificationDetails(
        slot: AlertSlot.dhuhr,
        mode: AlertSoundMode.azan,
        settings: makkahSettings,
      );
      expect(zohorDetails.android?.sound?.sound, 'azan_makkah');
      expect(zohorDetails.iOS?.sound, 'azan_makkah.caf');

      final madinahSettings = makkahSettings.copyWith(
        selectedAzanVoice: AzanVoice.madinah,
      );
      final maghribDetails = AzanNotificationService.buildNotificationDetails(
        slot: AlertSlot.maghrib,
        mode: AlertSoundMode.azan,
        settings: madinahSettings,
      );
      expect(maghribDetails.android?.sound?.sound, 'azan_madinah');
      expect(maghribDetails.iOS?.sound, 'azan_madinah.caf');

      final imsakDetails = AzanNotificationService.buildNotificationDetails(
        slot: AlertSlot.imsak,
        mode: AlertSoundMode.ringkas,
        settings: madinahSettings,
      );
      expect(imsakDetails.android?.sound?.sound, 'azan_ringkas');
      expect(imsakDetails.iOS?.sound, 'azan_ringkas.caf');

      // Lalai: respectPhoneSilentMode == true -> guna saluran notification (patuh Silent/Vibrate telefon)
      expect(
        zohorDetails.android?.channelId,
        contains('_notif_'),
      );
      // Jika pengguna pilih pintas mod senyap -> guna saluran alarm
      final alarmSettings = makkahSettings.copyWith(respectPhoneSilentMode: false);
      final alarmDetails = AzanNotificationService.buildNotificationDetails(
        slot: AlertSlot.dhuhr,
        mode: AlertSoundMode.azan,
        settings: alarmSettings,
      );
      expect(alarmDetails.android?.channelId, contains('_alarm_'));

      // Mod Getar Sahaja -> playSound mesti false & enableVibration true
      final vibrateDetails = AzanNotificationService.buildNotificationDetails(
        slot: AlertSlot.asr,
        mode: AlertSoundMode.getar,
        settings: makkahSettings,
      );
      expect(vibrateDetails.android?.playSound, isFalse);
      expect(vibrateDetails.android?.enableVibration, isTrue);
      expect(vibrateDetails.iOS?.presentSound, isFalse);
    });

    test('builds complete home widget payload with all 8 prayers (including Imsak & Dhuha)', () {
      final today = DailyPrayerTime(
        zone: 'WLY01',
        dateIso: '2027-01-01',
        hijri: '1448-07-22',
        dayName: 'Jumaat',
        imsak: DateTime(2027, 1, 1, 5, 54),
        fajr: DateTime(2027, 1, 1, 6, 4),
        syuruk: DateTime(2027, 1, 1, 7, 17),
        dhuha: DateTime(2027, 1, 1, 7, 42),
        dhuhr: DateTime(2027, 1, 1, 13, 19),
        asr: DateTime(2027, 1, 1, 16, 42),
        maghrib: DateTime(2027, 1, 1, 19, 16),
        isha: DateTime(2027, 1, 1, 20, 31),
        source: 'JAKIM e-Solat (Rasmi)',
        syncedAt: DateTime(2027, 1, 1, 6, 0),
      );

      final payload = HomeWidgetService.buildPayload(
        today: today,
        zoneDisplayLabel: 'WLY01 • Kuala Lumpur',
        zoneCode: 'WLY01',
        zoneLocation: 'Kuala Lumpur',
        nowMyt: DateTime(2027, 1, 1, 8, 15),
        qiblaBearingDegrees: 292.5,
        mode: HomeWidgetMode.invisible,
        colorPreset: HomeWidgetColorPreset.cyanGold,
      );

      // Pastikan tepat 4 saiz widget (4x1, 2x2, 4x2, 4x4) & 5 mod kaca
      expect(HomeWidgetSize.values.length, 4);
      expect(HomeWidgetMode.values.length, 5);
      expect(payload['zone_code'], 'WLY01');
      expect(payload['zone_location'], 'Kuala Lumpur');
      expect(payload['hijri_date'], '22 Rejab 1448H');
      expect(payload['date_malay_short'], 'Jumaat, 1 Jan 2027');
      expect(payload['current_key'], 'dhuha');
      expect(payload['widget_theme_mode'], 'invisible');
      expect(payload['widget_color_preset'], 'cyan_gold');
      expect(payload['qibla_label'], '293° BL');
      expect(payload['time_imsak'], '5:54 AM');
      expect(payload['time_dhuha'], '7:42 AM');
      expect(payload['time_fajr'], '6:04 AM');
      expect(payload['time_syuruk'], '7:17 AM');
      expect(payload['time_dhuhr'], '1:19 PM');
      expect(payload['time_asr'], '4:42 PM');
      expect(payload['time_maghrib'], '7:16 PM');
      expect(payload['time_isha'], '8:31 PM');
      // 2027-01-01 05:54 MYT (UTC+8) == 1798754040s == 1798754040000ms
      expect(payload['ms_imsak'], 1798754040000);
      expect(payload['ms_fajr_tomorrow'], isA<int>());
    });
  });

  testWidgets('renders NoorSolatApp and navigates cleanly across all 5 tabs',
      (tester) async {
    // Saiz skrin telefon moden (412 x 915 logical px)
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = AppStateProvider(
      cacheDb: PrayerCacheDb(customPath: inMemoryDatabasePath),
    );
    provider.isInitializing = false;
    provider.todayPrayer = DailyPrayerTime(
      zone: 'WLY01',
      dateIso: MalaysiaTime.formatIsoDate(MalaysiaTime.now()),
      hijri: '1448-07-22',
      dayName: 'Jumaat',
      imsak: DateTime(2027, 1, 1, 5, 54),
      fajr: DateTime(2027, 1, 1, 6, 4),
      syuruk: DateTime(2027, 1, 1, 7, 17),
      dhuha: DateTime(2027, 1, 1, 7, 42),
      dhuhr: DateTime(2027, 1, 1, 13, 19),
      asr: DateTime(2027, 1, 1, 16, 42),
      maghrib: DateTime(2027, 1, 1, 19, 16),
      isha: DateTime(2027, 1, 1, 20, 31),
      bearing: '292° 31′ 16″',
      source: 'JAKIM e-Solat (Rasmi)',
      syncedAt: DateTime(2027, 1, 1, 6, 0),
    );

    await tester.pumpWidget(NoorSolatApp(overrideProvider: provider));
    await tester.pump();

    expect(find.text('Waktu Penting Berpuasa'), findsOneWidget);
    expect(find.text('Jadual Waktu Solat Hari Ini'), findsOneWidget);

    // Tab Kiblat
    await tester.tap(find.text('Kiblat'));
    await tester.pump();
    expect(find.text('Kompas Kiblat'), findsOneWidget);

    // Tab Doa
    await tester.tap(find.text('Doa'));
    await tester.pump();
    expect(find.text('Doa Harian & Puasa'), findsOneWidget);

    // Tab Takwim
    await tester.tap(find.text('Takwim'));
    await tester.pump();
    expect(find.text('Kalendar Hijri & Puasa'), findsOneWidget);

    // Tab Tetapan (dahulunya Azan)
    await tester.tap(find.text('Tetapan'));
    await tester.pump();
    expect(find.text('Tetapan, Azan & Widget'), findsOneWidget);
  });
}
