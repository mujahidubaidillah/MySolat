/// Mewakili satu zon waktu solat rasmi JAKIM (cth: WLY01, SGR01, JHR02).
class JakimZone {
  final String code;
  final String negeri;
  final String daerah;

  const JakimZone({
    required this.code,
    required this.negeri,
    required this.daerah,
  });

  factory JakimZone.fromJson(Map<String, dynamic> json) {
    return JakimZone(
      code: (json['jakimCode'] ?? json['zone'] ?? '').toString().toUpperCase(),
      negeri: (json['negeri'] ?? json['state'] ?? '').toString(),
      daerah: (json['daerah'] ?? json['district'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'jakimCode': code,
        'negeri': negeri,
        'daerah': daerah,
      };

  String get shortLabel => '$code • $negeri';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JakimZone &&
          runtimeType == other.runtimeType &&
          code == other.code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => '$code ($negeri - $daerah)';
}
