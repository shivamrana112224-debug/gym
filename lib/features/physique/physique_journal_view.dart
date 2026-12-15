import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/physique_models.dart';
import 'physique_compare_screen.dart';
import 'physique_entry_editor_screen.dart';
import 'physique_measurements_screen.dart';
import 'physique_media_viewer_screen.dart';

enum _PhysiqueFilter { all, photos, videos, weight }

/// Private offline Physique Progress Journal embedded inside the Progress tab.
class PhysiqueJournalView extends ConsumerStatefulWidget {
  const PhysiqueJournalView({super.key});

  @override
  ConsumerState<PhysiqueJournalView> createState() =>
      _PhysiqueJournalViewState();
}

class _PhysiqueJournalViewState extends ConsumerState<PhysiqueJournalView> {
  _PhysiqueFilter _filter = _PhysiqueFilter.all;
  bool _authInProgress = false;
  String? _authError;

  Future<void> _authenticate() async {
    if (_authInProgress) return;
    setState(() {
      _authInProgress = true;
      _authError = null;
    });
    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        ref.read(physiqueSessionUnlockedProvider.notifier).state = true;
        return;
      }
      final didAuth = await auth.authenticate(
        localizedReason: 'Unlock your private Physique Progress Journal',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (didAuth) {
        ref.read(physiqueSessionUnlockedProvider.notifier).state = true;
      } else {
        setState(() => _authError = 'Authentication cancelled.');
      }
    } catch (e) {
      setState(() => _authError = 'Device authentication unavailable: $e');
    } finally {
      if (mounted) setState(() => _authInProgress = false);
    }
  }

  int _isoWeekNumber(DateTime date) {
    final dayOfYear = int.parse(DateFormat('D').format(date));
    return ((dayOfYear - date.weekday + 10) / 7).floor().clamp(1, 53);
  }

  @override
  Widget build(BuildContext context) {
    final lockEnabled =
        ref.watch(physiqueBiometricLockProvider).valueOrNull ?? false;
    final unlocked = ref.watch(physiqueSessionUnlockedProvider);
    final privacyMode =
        ref.watch(physiquePrivacyModeProvider).valueOrNull ?? false;

    if (lockEnabled && !unlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.primaryOrange,
                  size: 44,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Physique Journal Locked',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Authenticate with Face ID, Touch ID, or device PIN to view your private progress photos and measurements.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 13,
                  ),
                ),
                if (_authError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _authError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.push, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _authInProgress ? null : _authenticate,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(_authInProgress ? 'Unlocking...' : 'Unlock'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final entriesAsync = ref.watch(physiqueEntriesProvider);

    return entriesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primaryOrange),
      ),
      error: (e, _) => Center(
        child: Text(
          'Error loading physique journal: $e',
          style: const TextStyle(color: AppColors.push),
        ),
      ),
      data: (entries) {
        final filtered = entries.where((e) {
          switch (_filter) {
            case _PhysiqueFilter.all:
              return true;
            case _PhysiqueFilter.photos:
              return e.photoCount > 0;
            case _PhysiqueFilter.videos:
              return e.videoCount > 0;
            case _PhysiqueFilter.weight:
              return e.bodyWeight != null;
          }
        }).toList();

        return ListView(
          key: const PageStorageKey('physique_journal_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _buildActionRow(context, entries),
            const SizedBox(height: 12),
            _buildFilterChips(),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              _buildEmptyState(context)
            else
              ...List.generate(filtered.length, (index) {
                final entry = filtered[index];
                final prevWeightEntry = _findPreviousWeight(entries, entry);
                return _PhysiqueTimelineCard(
                  entry: entry,
                  weekNumber: _isoWeekNumber(
                    DateTime.tryParse(entry.entryDate) ?? DateTime.now(),
                  ),
                  previousWeight: prevWeightEntry?.bodyWeight,
                  privacyBlur: privacyMode,
                  onEdit: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PhysiqueEntryEditorScreen(existingEntry: entry),
                    ),
                  ),
                  onMediaTap: (media) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PhysiqueMediaViewerScreen(
                        media: media,
                        entryDate: entry.entryDate,
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 8),
            const Text(
              'Stored 100% locally in private app storage. No photos or videos ever leave your device.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.secondaryText, fontSize: 11),
            ),
          ],
        );
      },
    );
  }

  PhysiqueEntry? _findPreviousWeight(
    List<PhysiqueEntry> allNewestFirst,
    PhysiqueEntry current,
  ) {
    final idx = allNewestFirst.indexWhere((e) => e.id == current.id);
    if (idx < 0) return null;
    for (var i = idx + 1; i < allNewestFirst.length; i++) {
      if (allNewestFirst[i].bodyWeight != null) return allNewestFirst[i];
    }
    return null;
  }

  Widget _buildActionRow(BuildContext context, List<PhysiqueEntry> entries) {
    final entriesWithPhotos = entries.where((e) => e.photoCount > 0).toList();

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PhysiqueEntryEditorScreen(),
                ),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Entry'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: entriesWithPhotos.isEmpty
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            PhysiqueCompareScreen(entries: entriesWithPhotos),
                      ),
                    ),
              icon: const Icon(Icons.compare, size: 17),
              label: const Text('Compare'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 46,
          width: 46,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PhysiqueMeasurementsScreen(entries: entries),
              ),
            ),
            child: const Icon(Icons.straighten, size: 20),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    final items = [
      (_PhysiqueFilter.all, 'All'),
      (_PhysiqueFilter.photos, 'Photos'),
      (_PhysiqueFilter.videos, 'Videos'),
      (_PhysiqueFilter.weight, 'Body Weight'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((item) {
          final selected = _filter == item.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(item.$2),
              selected: selected,
              selectedColor: AppColors.primaryOrange,
              onSelected: (_) => setState(() => _filter = item.$1),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.photo_library_outlined,
            color: AppColors.primaryOrange,
            size: 36,
          ),
          const SizedBox(height: 10),
          const Text(
            'Optional Physique Progress Journal',
            style: TextStyle(
              color: AppColors.primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Log weekly body weight, measurements, or private progress photos & videos. Everything stays offline on your device.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _PhysiqueTimelineCard extends ConsumerWidget {
  const _PhysiqueTimelineCard({
    required this.entry,
    required this.weekNumber,
    required this.previousWeight,
    required this.privacyBlur,
    required this.onEdit,
    required this.onMediaTap,
  });

  final PhysiqueEntry entry;
  final int weekNumber;
  final double? previousWeight;
  final bool privacyBlur;
  final VoidCallback onEdit;
  final ValueChanged<PhysiqueMedia> onMediaTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(physiqueRepositoryProvider);
    final weightDelta = (entry.bodyWeight != null && previousWeight != null)
        ? entry.bodyWeight! - previousWeight!
        : null;

    final parsedDate = DateTime.tryParse(entry.entryDate);
    final dateTitle = parsedDate != null
        ? DateFormat('MMM d, yyyy').format(parsedDate)
        : entry.entryDate;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryOrange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Week $weekNumber',
                  style: const TextStyle(
                    color: AppColors.primaryOrange,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dateTitle,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (entry.bodyWeight != null) ...[
                Text(
                  '${entry.bodyWeight!.toStringAsFixed(1)} kg',
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (weightDelta != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      '(${weightDelta >= 0 ? '+' : ''}${weightDelta.toStringAsFixed(1)})',
                      style: TextStyle(
                        color: weightDelta >= 0
                            ? AppColors.primaryOrange
                            : AppColors.success,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
              IconButton(
                icon: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.secondaryText,
                  size: 18,
                ),
                onPressed: onEdit,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (entry.media.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: entry.media.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final m = entry.media[idx];
                  final isVideo = m.mediaType == PhysiqueMediaType.video;
                  return GestureDetector(
                    onTap: () => onMediaTap(m),
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (isVideo)
                            const Center(
                              child: Icon(
                                Icons.play_circle_fill,
                                color: AppColors.dropSet,
                                size: 32,
                              ),
                            )
                          else
                            FutureBuilder<File>(
                              future: repo.resolveRelativeFile(
                                m.thumbnailPath ?? m.localFilePath,
                              ),
                              builder: (_, snap) {
                                if (!snap.hasData) {
                                  return const SizedBox.shrink();
                                }
                                Widget img = Hero(
                                  tag: 'physique_media_${m.id}',
                                  child: Image.file(
                                    snap.data!,
                                    fit: BoxFit.cover,
                                  ),
                                );
                                if (privacyBlur) {
                                  img = ImageFiltered(
                                    imageFilter: ImageFilter.blur(
                                      sigmaX: 12,
                                      sigmaY: 12,
                                    ),
                                    child: img,
                                  );
                                }
                                return img;
                              },
                            ),
                          Positioned(
                            left: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isVideo ? 'Video' : m.poseType.label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (entry.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              entry.notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
