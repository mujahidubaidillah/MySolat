enum DoaCategory {
  puasa,
  solat,
  harian,
  pagiPetang,
}

extension DoaCategoryMeta on DoaCategory {
  String get label {
    switch (this) {
      case DoaCategory.puasa:
        return 'Puasa & Ramadhan';
      case DoaCategory.solat:
        return 'Solat & Azan';
      case DoaCategory.harian:
        return 'Doa Harian';
      case DoaCategory.pagiPetang:
        return 'Pagi & Petang';
    }
  }
}

class DoaItem {
  final String id;
  final String title;
  final DoaCategory category;
  final String arabic;
  final String rumi;
  final String translation;
  final String reference;

  const DoaItem({
    required this.id,
    required this.title,
    required this.category,
    required this.arabic,
    required this.rumi,
    required this.translation,
    required this.reference,
  });
}
