/// Utiliti masa khusus untuk Waktu Piawai Malaysia (MYT / Asia/Kuala_Lumpur, UTC+8).
///
/// Memastikan semua perbandingan waktu solat, kiraan detik undur (countdown),
/// dan penukaran hari tepat mengikut waktu rasmi JAKIM walaupun tetapan zon
/// masa peranti berubah.
class MalaysiaTime {
  MalaysiaTime._();

  static const Duration utcOffset = Duration(hours: 8);

  /// Mengembalikan masa semasa dalam waktu tempatan Malaysia (UTC+8),
  /// diwakili sebagai DateTime dengan komponen tahun/bulan/hari/jam/minit/saat MYT.
  static DateTime now() {
    final utc = DateTime.now().toUtc();
    return fromUtc(utc);
  }

  /// Menukar DateTime UTC kepada komponen waktu Malaysia (UTC+8).
  static DateTime fromUtc(DateTime utc) {
    final shifted = utc.toUtc().add(utcOffset);
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
      shifted.millisecond,
    );
  }

  /// Menukar timestamp Unix (saat) kepada DateTime waktu Malaysia (UTC+8).
  static DateTime fromUnixSeconds(int unixSeconds) {
    final utc = DateTime.fromMillisecondsSinceEpoch(
      unixSeconds * 1000,
      isUtc: true,
    );
    return fromUtc(utc);
  }

  /// Menukar tarikh + rentetan masa "HH:mm:ss" atau "HH:mm" dari JAKIM kepada DateTime.
  static DateTime parseJakimDateTime(DateTime dateOnly, String hms) {
    final parts = hms.trim().split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final second = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
    return DateTime(
      dateOnly.year,
      dateOnly.month,
      dateOnly.day,
      hour,
      minute,
      second,
    );
  }

  /// Format tarikh ISO 'yyyy-MM-dd'.
  static String formatIsoDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Format waktu 12-jam gaya Malaysia, contoh: '6:04 PG' atau '7:16 PTG' / '1:19 PTG'.
  static String formatTime12h(DateTime dt, {bool malaySuffix = false}) {
    final hour24 = dt.hour;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    if (malaySuffix) {
      final suffix = hour24 < 12
          ? 'PG'
          : (hour24 < 19 ? 'PTG' : 'MLM');
      return '$hour12:$min $suffix';
    }
    final suffix = hour24 < 12 ? 'AM' : 'PM';
    return '$hour12:$min $suffix';
  }

  /// Format durasi kepada 'JJ:MM:SS'.
  static String formatCountdown(Duration d) {
    if (d.isNegative) return '00:00:00';
    final hours = d.inHours.toString().padLeft(2, '0');
    final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Format durasi kepada teks Melayu ringkas, contoh: '13 jam 12 minit'.
  static String formatDurationMalay(Duration d) {
    if (d.isNegative) return '0 minit';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h == 0) return '$m minit';
    if (m == 0) return '$h jam';
    return '$h jam $m minit';
  }

  /// Nama hari Bahasa Melayu berdasarkan DateTime.weekday (1=Isnin..7=Ahad).
  static String malayWeekday(int weekday) {
    const names = {
      DateTime.monday: 'Isnin',
      DateTime.tuesday: 'Selasa',
      DateTime.wednesday: 'Rabu',
      DateTime.thursday: 'Khamis',
      DateTime.friday: 'Jumaat',
      DateTime.saturday: 'Sabtu',
      DateTime.sunday: 'Ahad',
    };
    return names[weekday] ?? '';
  }

  /// Nama bulan Masihi dalam Bahasa Melayu.
  static String malayGregorianMonth(int month) {
    const months = [
      '',
      'Januari',
      'Februari',
      'Mac',
      'April',
      'Mei',
      'Jun',
      'Julai',
      'Ogos',
      'September',
      'Oktober',
      'November',
      'Disember',
    ];
    if (month < 1 || month > 12) return '';
    return months[month];
  }

  /// Format tarikh penuh Bahasa Melayu: 'Jumaat, 1 Januari 2027'.
  static String formatFullMalayDate(DateTime dt) {
    return '${malayWeekday(dt.weekday)}, ${dt.day} ${malayGregorianMonth(dt.month)} ${dt.year}';
  }

  /// Format tarikh ringkas Bahasa Melayu untuk widget: 'Jumaat, 1 Jan 2027'.
  static String formatShortMalayDate(DateTime dt) {
    const shortMonths = [
      '',
      'Jan',
      'Feb',
      'Mac',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Ogo',
      'Sep',
      'Okt',
      'Nov',
      'Dis',
    ];
    final m = (dt.month >= 1 && dt.month <= 12) ? shortMonths[dt.month] : '';
    return '${malayWeekday(dt.weekday)}, ${dt.day} $m ${dt.year}';
  }

  /// Parse tarikh format JAKIM seperti '01-Jan-2027' atau '2027-01-01'.
  static DateTime parseJakimDate(String raw) {
    final trimmed = raw.trim();
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
      return DateTime.parse(trimmed);
    }
    final parts = trimmed.split('-');
    if (parts.length == 3) {
      final day = int.tryParse(parts[0]) ?? 1;
      final year = int.tryParse(parts[2]) ?? 2027;
      final monthKey = parts[1].toLowerCase();
      const monthMap = {
        'jan': 1,
        'feb': 2,
        'mar': 3,
        'mac': 3,
        'apr': 4,
        'may': 5,
        'mei': 5,
        'jun': 6,
        'jul': 7,
        'aug': 8,
        'ogo': 8,
        'sep': 9,
        'oct': 10,
        'okt': 10,
        'nov': 11,
        'dec': 12,
        'dis': 12,
      };
      final month = monthMap[monthKey.substring(0, monthKey.length >= 3 ? 3 : monthKey.length)] ?? 1;
      return DateTime(year, month, day);
    }
    return now();
  }
}
