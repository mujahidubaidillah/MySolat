import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../data/doa_repository.dart';
import '../models/doa_item.dart';
import '../providers/app_state_provider.dart';

/// Skrin Doa Harian & Doa Khusus Berpuasa dengan carian, kategori, kegemaran
/// dan pelaras saiz tulisan Arab.
class DoaScreen extends StatefulWidget {
  final DoaCategory? initialCategory;

  const DoaScreen({super.key, this.initialCategory});

  @override
  State<DoaScreen> createState() => _DoaScreenState();
}

class _DoaScreenState extends State<DoaScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  DoaCategory? _selectedCategory;
  bool _favoritesOnly = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void didUpdateWidget(covariant DoaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != null &&
        widget.initialCategory != oldWidget.initialCategory) {
      setState(() {
        _selectedCategory = widget.initialCategory;
        _favoritesOnly = false;
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();

    final filtered = DoaRepository.allDuas.where((doa) {
      if (_favoritesOnly && !state.favoriteDoaIds.contains(doa.id)) {
        return false;
      }
      if (_selectedCategory != null && doa.category != _selectedCategory) {
        return false;
      }
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return doa.title.toLowerCase().contains(q) ||
            doa.rumi.toLowerCase().contains(q) ||
            doa.translation.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doa Harian & Puasa'),
        actions: [
          IconButton(
            tooltip: 'Kecilkan tulisan Arab',
            onPressed: () => state.updateArabicFontSize(state.arabicFontSize - 2),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'Besarkan tulisan Arab',
            onPressed: () => state.updateArabicFontSize(state.arabicFontSize + 2),
            icon: const Icon(Icons.text_increase_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Carian
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'Cari doa (cth: berbuka, sahur, niat puasa, azan)...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE3ECE8)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE3ECE8)),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          // Penapis Kategori
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChip(
                  label: 'Semua',
                  selected: _selectedCategory == null && !_favoritesOnly,
                  onTap: () => setState(() {
                    _selectedCategory = null;
                    _favoritesOnly = false;
                  }),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Kegemaran (${state.favoriteDoaIds.length})',
                  icon: Icons.favorite_rounded,
                  selected: _favoritesOnly,
                  onTap: () => setState(() {
                    _favoritesOnly = !_favoritesOnly;
                    if (_favoritesOnly) _selectedCategory = null;
                  }),
                ),
                const SizedBox(width: 8),
                ...DoaCategory.values.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChip(
                      label: cat.label,
                      selected: _selectedCategory == cat && !_favoritesOnly,
                      onTap: () => setState(() {
                        _selectedCategory = cat;
                        _favoritesOnly = false;
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Tiada doa ditemui untuk tapisan ini.',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final doa = filtered[index];
                      final isFav = state.favoriteDoaIds.contains(doa.id);
                      final isTodayPick =
                          DoaRepository.doaOfTheDay(state.currentMyt).id ==
                              doa.id;
                      return _DoaCard(
                        doa: doa,
                        isFavorite: isFav,
                        isDoaOfTheDay: isTodayPick,
                        arabicFontSize: state.arabicFontSize,
                        onToggleFavorite: () => state.toggleFavoriteDoa(doa.id),
                        onCopy: () {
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
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 14,
              color: selected ? Colors.white : AppTheme.emeraldPrimary,
            ),
            const SizedBox(width: 4),
          ],
          Text(label),
        ],
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.emeraldDeep,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppTheme.textPrimary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected ? AppTheme.emeraldDeep : const Color(0xFFDDE7E2),
        ),
      ),
      showCheckmark: false,
    );
  }
}

class _DoaCard extends StatelessWidget {
  final DoaItem doa;
  final bool isFavorite;
  final bool isDoaOfTheDay;
  final double arabicFontSize;
  final VoidCallback onToggleFavorite;
  final VoidCallback onCopy;

  const _DoaCard({
    required this.doa,
    required this.isFavorite,
    this.isDoaOfTheDay = false,
    required this.arabicFontSize,
    required this.onToggleFavorite,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final isPuasa = doa.category == DoaCategory.puasa;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isPuasa
                                  ? AppTheme.goldSoft
                                  : AppTheme.emeraldSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              doa.category.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: isPuasa
                                    ? const Color(0xFF9A6700)
                                    : AppTheme.emeraldDeep,
                              ),
                            ),
                          ),
                          if (isDoaOfTheDay)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.emeraldDeep,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'DOA HARI INI',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFFDE68A),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        doa.title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onCopy,
                  tooltip: 'Salin doa',
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 19,
                    color: AppTheme.textSecondary,
                  ),
                ),
                IconButton(
                  onPressed: onToggleFavorite,
                  tooltip: 'Simpan kegemaran',
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 21,
                    color: isFavorite ? Colors.redAccent : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Teks Arab
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.surfaceBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                doa.arabic,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: AppTheme.arabicStyle(fontSize: arabicFontSize),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              doa.rumi,
              style: const TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                color: AppTheme.emeraldDeep,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              doa.translation,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textPrimary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Rujukan: ${doa.reference}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
