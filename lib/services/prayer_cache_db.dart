import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/daily_prayer_time.dart';

/// Pangkalan data SQLite tempatan untuk menyimpan jadual waktu solat rasmi JAKIM.
///
/// Membolehkan aplikasi kekal berfungsi 100% tepat secara offline sambil
/// menjejak tarikh terakhir disegerakkan (sync harian) untuk setiap zon.
class PrayerCacheDb {
  static const String _dbName = 'noor_solat_cache.db';
  static const int _dbVersion = 1;

  Database? _db;
  final String? customPath;

  PrayerCacheDb({this.customPath});

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath = customPath ?? p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE daily_prayers (
            zone TEXT NOT NULL,
            date_iso TEXT NOT NULL,
            hijri TEXT NOT NULL,
            day_name TEXT NOT NULL,
            imsak TEXT NOT NULL,
            fajr TEXT NOT NULL,
            syuruk TEXT NOT NULL,
            dhuha TEXT NOT NULL,
            dhuhr TEXT NOT NULL,
            asr TEXT NOT NULL,
            maghrib TEXT NOT NULL,
            isha TEXT NOT NULL,
            bearing TEXT,
            source TEXT NOT NULL,
            synced_at TEXT NOT NULL,
            PRIMARY KEY (zone, date_iso)
          )
        ''');

        await db.execute('''
          CREATE TABLE sync_meta (
            zone TEXT NOT NULL,
            year_month TEXT NOT NULL,
            last_synced_date TEXT NOT NULL,
            last_synced_at TEXT NOT NULL,
            source TEXT NOT NULL,
            PRIMARY KEY (zone, year_month)
          )
        ''');
      },
    );
    return _db!;
  }

  /// Simpan atau kemas kini senarai jadual harian untuk satu zon & bulan.
  Future<void> upsertMonthlyTimes({
    required String zone,
    required String yearMonth,
    required List<DailyPrayerTime> days,
    required String syncedDateIso,
    required DateTime syncedAt,
    required String source,
  }) async {
    final db = await database;
    final batch = db.batch();
    for (final day in days) {
      batch.insert(
        'daily_prayers',
        day.toDbRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    batch.insert(
      'sync_meta',
      {
        'zone': zone.toUpperCase(),
        'year_month': yearMonth,
        'last_synced_date': syncedDateIso,
        'last_synced_at': syncedAt.toIso8601String(),
        'source': source,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await batch.commit(noResult: true);
  }

  /// Dapatkan waktu solat bagi satu tarikh dan zon tertentu dari cache tempatan.
  Future<DailyPrayerTime?> getPrayerTime(String zone, String dateIso) async {
    final db = await database;
    final rows = await db.query(
      'daily_prayers',
      where: 'zone = ? AND date_iso = ?',
      whereArgs: [zone.toUpperCase(), dateIso],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DailyPrayerTime.fromDbRow(rows.first);
  }

  /// Dapatkan semua hari yang tersimpan bagi satu zon & bulan ('yyyy-MM').
  Future<List<DailyPrayerTime>> getMonthPrayerTimes(
    String zone,
    String yearMonth,
  ) async {
    final db = await database;
    final rows = await db.query(
      'daily_prayers',
      where: 'zone = ? AND date_iso LIKE ?',
      whereArgs: [zone.toUpperCase(), '$yearMonth-%'],
      orderBy: 'date_iso ASC',
    );
    return rows.map(DailyPrayerTime.fromDbRow).toList();
  }

  /// Dapatkan jadual untuk beberapa hari akan datang (cth. 7 hari untuk jadual Azan).
  Future<List<DailyPrayerTime>> getUpcomingPrayerTimes(
    String zone,
    String startDateIso, {
    int limit = 10,
  }) async {
    final db = await database;
    final rows = await db.query(
      'daily_prayers',
      where: 'zone = ? AND date_iso >= ?',
      whereArgs: [zone.toUpperCase(), startDateIso],
      orderBy: 'date_iso ASC',
      limit: limit,
    );
    return rows.map(DailyPrayerTime.fromDbRow).toList();
  }

  /// Semak sama ada zon & bulan tersebut telah disegerakkan hari ini ([todayIso]).
  Future<bool> isSyncedToday(
    String zone,
    String yearMonth,
    String todayIso,
  ) async {
    final db = await database;
    final rows = await db.query(
      'sync_meta',
      where: 'zone = ? AND year_month = ?',
      whereArgs: [zone.toUpperCase(), yearMonth],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    return rows.first['last_synced_date'] == todayIso;
  }

  /// Mendapatkan metadata sync terakhir bagi sesuatu zon & bulan.
  Future<Map<String, dynamic>?> getSyncMeta(
    String zone,
    String yearMonth,
  ) async {
    final db = await database;
    final rows = await db.query(
      'sync_meta',
      where: 'zone = ? AND year_month = ?',
      whereArgs: [zone.toUpperCase(), yearMonth],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
