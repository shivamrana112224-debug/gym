import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/premium_segmented_control.dart';
import '../../data/models/body_measurement_part.dart';
import '../../data/models/physique_models.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/body_progress_repository.dart';
import '../physique/physique_media_viewer_screen.dart';
import '../settings/settings_screen.dart';
import 'widgets/body_entry_sheets.dart';
import 'widgets/interactive_body_model.dart';

class BodyScreen extends ConsumerStatefulWidget {
  const BodyScreen({super.key});

  @override
  ConsumerState<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends ConsumerState<BodyScreen> {
  String? _selectedPartKey;
  bool _symmetryExpanded = false;

  // Simplified Records upload state
  final ImagePicker _picker = ImagePicker();
  File? _pendingFile;
  bool _pendingIsVideo = false;
  DateTime _recordDate = DateTime.now();
  bool _savingRecord = false;
  bool _newestFirst = true;

  Future<void> _pickMedia({required bool isVideo}) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(
                isVideo
                    ? Icons.video_library_rounded
                    : Icons.photo_library_rounded,
                color: AppColors.primaryOrange,
              ),
              title: Text(
                isVideo
                    ? 'Choose Video from Gallery'
                    : 'Choose Photo from Gallery',
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: Icon(
                isVideo ? Icons.videocam_rounded : Icons.camera_alt_rounded,
                color: AppColors.primaryOrange,
              ),
              title: Text(
                isVideo ? 'Record Video with Camera' : 'Take Photo with Camera',
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;

    final XFile? picked = isVideo
        ? await _picker.pickVideo(source: source)
        : await _picker.pickImage(source: source, imageQuality: 92);
    if (picked == null || !mounted) return;

    setState(() {
      _pendingFile = File(picked.path);
      _pendingIsVideo = isVideo;
    });
  }

  Future<void> _savePendingRecord() async {
    if (_pendingFile == null || _savingRecord) return;
    setState(() => _savingRecord = true);

    try {
      final repo = ref.read(physiqueRepositoryProvider);
      final dateYmd = DateFormat('yyyy-MM-dd').format(_recordDate);
      final weekStartYmd = DateFormat(
        'yyyy-MM-dd',
      ).format(AnalyticsRepository.startOfWeek(_recordDate));
      final nowIso = DateTime.now().toIso8601String();

      // Reuse an existing entry on the same date if one exists, else create one.
      final existingEntries = await repo.getAllEntries();
      final match = existingEntries
          .where((e) => e.entryDate == dateYmd)
          .firstOrNull;

      final entry =
          match ??
          await repo.saveEntry(
            PhysiqueEntry(
              entryDate: dateYmd,
              weekStartDate: weekStartYmd,
              measurementUnit: MeasurementUnit.cm,
              notes: '',
              createdAt: nowIso,
              updatedAt: nowIso,
            ),
          );

      if (_pendingIsVideo) {
        await repo.addVideo(
          entryId: entry.id!,
          sourceFile: _pendingFile!,
          poseType: PhysiquePoseType.other,
        );
      } else {
        await repo.addPhoto(
          entryId: entry.id!,
          sourceFile: _pendingFile!,
          poseType: PhysiquePoseType.front,
        );
      }

      ref.read(physiqueDataVersionProvider.notifier).state++;
      if (!mounted) return;
      setState(() {
        _pendingFile = null;
        _savingRecord = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Record saved locally.')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingRecord = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save record: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final subTab = ref.watch(bodySubTabIndexProvider).clamp(0, 1);
    final weightAsync = ref.watch(bodyWeightLogsProvider);
    final recordsAsync = ref.watch(bodyMeasurementRecordsProvider);
    final settingsAsync = ref.watch(bodySettingsProvider);
    final physiqueAsync = ref.watch(physiqueEntriesProvider);

    final settings = settingsAsync.valueOrNull ?? const <String, String>{};
    final unit = (settings['measurement_unit'] == 'in') ? 'in' : 'cm';
    final weightUnit = (settings['body_weight_unit'] == 'lbs') ? 'lbs' : 'kg';
    final heightStr = settings['user_height_cm'] ?? '';
    final targetWeightStr = settings['target_weight_kg'] ?? '';
    final heightCm = double.tryParse(heightStr);

    final weightLogs = weightAsync.valueOrNull ?? [];
    final records = recordsAsync.valueOrNull ?? [];
    final physiqueEntries = physiqueAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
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
                              'My Body',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Track your body weight & measurements.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _MeasurementUnitToggle(
                        unit: unit,
                        onChanged: (nextUnit) async {
                          if (nextUnit == unit) return;
                          await ref
                              .read(bodyProgressRepositoryProvider)
                              .saveBodySetting('measurement_unit', nextUnit);
                          ref.read(bodyDataVersionProvider.notifier).state++;
                        },
                      ),
                      const SizedBox(width: 8),
                      AppIconButton(
                        tooltip: 'Settings & Backup',
                        icon: Icons.settings_outlined,
                        color: AppColors.primaryOrange,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  PremiumSegmentedControl<int>(
                    selectedValue: subTab,
                    options: const [
                      SegmentOption(
                        value: 0,
                        label: 'Measurements',
                        icon: Icons.straighten_rounded,
                      ),
                      SegmentOption(
                        value: 1,
                        label: 'Records',
                        icon: Icons.photo_library_outlined,
                      ),
                    ],
                    onChanged: (val) =>
                        ref.read(bodySubTabIndexProvider.notifier).state = val,
                  ),
                ],
              ),
            ),

            Expanded(
              child: AnimatedSwitcher(
                duration: AppMotion.effective(
                  context,
                  AppMotion.smallTransition,
                ),
                child: subTab == 0
                    ? KeyedSubtree(
                        key: const ValueKey('body_measurements'),
                        child: _buildMeasurementsTab(
                          context: context,
                          unit: unit,
                          weightUnit: weightUnit,
                          heightCm: heightCm,
                          heightStr: heightStr,
                          targetWeightStr: targetWeightStr,
                          weightLogs: weightLogs,
                          records: records,
                        ),
                      )
                    : KeyedSubtree(
                        key: const ValueKey('body_records'),
                        child: _buildRecordsTab(
                          context: context,
                          physiqueEntries: physiqueEntries,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurementsTab({
    required BuildContext context,
    required String unit,
    required String weightUnit,
    required double? heightCm,
    required String heightStr,
    required String targetWeightStr,
    required List<BodyWeightLog> weightLogs,
    required List<BodyMeasurementRecord> records,
  }) {
    final latestByPart = BodyProgressRepository.latestByPart(records);
    final latestWeightKg = weightLogs.isNotEmpty
        ? weightLogs.first.weightKg
        : null;
    final bodyFatRec = latestByPart['body_fat_pct'];
    final bmi = (heightCm != null && heightCm > 0 && latestWeightKg != null)
        ? latestWeightKg / math.pow(heightCm / 100.0, 2)
        : null;
    final symmetry = BodyProgressRepository.computeSymmetry(records);

    return ListView(
      key: const PageStorageKey<String>('body_measurements_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        // Interactive Anatomical Model + Digital Weighing Scale
        InteractiveBodyModel(
          unit: unit,
          latestByPart: latestByPart,
          latestWeightKg: latestWeightKg,
          weightUnit: weightUnit,
          selectedPartKey: _selectedPartKey,
          onTapPart: (part) async {
            setState(() => _selectedPartKey = part.key);
            await showBodyPartEntrySheet(
              context: context,
              ref: ref,
              part: part,
              allRecords: records,
              preferredUnit: unit,
            );
          },
          onTapScale: () => showLogBodyWeightSheet(
            context: context,
            ref: ref,
            weightLogs: weightLogs,
            preferredWeightUnit: weightUnit,
          ),
        ),
        const SizedBox(height: 10),

        // Height / Body Fat % / BMI Strip
        Row(
          children: [
            Expanded(
              child: _BodyMetricTile(
                icon: Icons.height_rounded,
                label: 'Height',
                value: heightCm != null
                    ? '${heightCm.toStringAsFixed(1)} cm'
                    : 'Not set',
                onTap: () => showHeightAndTargetSheet(
                  context: context,
                  ref: ref,
                  currentHeightCm: heightStr,
                  currentTargetKg: targetWeightStr,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BodyMetricTile(
                icon: Icons.percent_rounded,
                label: 'Body Fat',
                value: bodyFatRec != null
                    ? '${bodyFatRec.valueCm.toStringAsFixed(1)} %'
                    : '—',
                onTap: () {
                  final part = BodyPartsCatalog.byKey['body_fat_pct']!;
                  showBodyPartEntrySheet(
                    context: context,
                    ref: ref,
                    part: part,
                    allRecords: records,
                    preferredUnit: unit,
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BodyMetricTile(
                icon: Icons.calculate_outlined,
                label: 'BMI',
                value: bmi != null ? bmi.toStringAsFixed(1) : '—',
                onTap: () => showHeightAndTargetSheet(
                  context: context,
                  ref: ref,
                  currentHeightCm: heightStr,
                  currentTargetKg: targetWeightStr,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Record Measurements CTA
        PrimaryBlueButton(
          label: 'Record Measurements',
          icon: Icons.add_rounded,
          height: 48,
          onPressed: () => showRecordAllMeasurementsSheet(
            context: context,
            ref: ref,
            preferredUnit: unit,
          ),
        ),
        const SizedBox(height: 12),

        // Compact expandable Body Symmetry Card
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              InkWell(
                onTap: () =>
                    setState(() => _symmetryExpanded = !_symmetryExpanded),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.balance_rounded,
                        size: 19,
                        color: AppColors.primaryOrange,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Body Symmetry',
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        _symmetryExpanded
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.chevron_right_rounded,
                        color: AppColors.secondaryText,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: AppMotion.effective(
                  context,
                  AppMotion.smallTransition,
                ),
                curve: AppMotion.easeOut,
                child: _symmetryExpanded
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: symmetry.isEmpty
                            ? const Text(
                                'Log both left and right measurements (e.g. L. Biceps & R. Biceps) to compare side-by-side symmetry.',
                                style: TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 12,
                                ),
                              )
                            : Column(
                                children: symmetry
                                    .map(
                                      (s) => Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: _SymmetryCard(
                                          comparison: s,
                                          unit: unit,
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRecordsTab({
    required BuildContext context,
    required List<PhysiqueEntry> physiqueEntries,
  }) {
    // Flatten all saved media items with their entry date
    final mediaItems = <({PhysiqueMedia media, String entryDate})>[];
    for (final entry in physiqueEntries) {
      for (final m in entry.media) {
        mediaItems.add((media: m, entryDate: entry.entryDate));
      }
    }
    mediaItems.sort((a, b) {
      final cmp = _newestFirst
          ? b.entryDate.compareTo(a.entryDate)
          : a.entryDate.compareTo(b.entryDate);
      if (cmp != 0) return cmp;
      return _newestFirst
          ? (b.media.id ?? 0).compareTo(a.media.id ?? 0)
          : (a.media.id ?? 0).compareTo(b.media.id ?? 0);
    });

    return ListView(
      key: const PageStorageKey<String>('body_records_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // Upload Photo or Video Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.cloud_upload_outlined,
                size: 30,
                color: AppColors.primaryOrange,
              ),
              const SizedBox(height: 8),
              const Text(
                'Upload Photo or Video',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Select from gallery or use camera',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
              ),
              if (_pendingFile != null) ...[
                const SizedBox(height: 12),
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 110,
                        width: 110,
                        child: _pendingIsVideo
                            ? Container(
                                color: AppColors.elevatedSurface,
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.videocam_rounded,
                                      color: AppColors.primaryOrange,
                                      size: 30,
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Video Ready',
                                      style: TextStyle(
                                        color: AppColors.primaryText,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Image.file(_pendingFile!, fit: BoxFit.cover),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _pendingFile = null),
                      icon: const CircleAvatar(
                        radius: 12,
                        backgroundColor: Colors.black87,
                        child: Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _pickMedia(isVideo: false),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.camera_alt_outlined, size: 17),
                      label: const Text('Add Photo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickMedia(isVideo: true),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Add Video'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Date Selector Row
        Row(
          children: [
            const Text(
              'Date',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _recordDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _recordDate = picked);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border, width: 0.85),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 16,
                        color: AppColors.secondaryText,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          DateFormat('MMM d, yyyy').format(_recordDate),
                          style: const TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Save Record Button
        PrimaryBlueButton(
          label: _savingRecord ? 'Saving...' : 'Save Record',
          icon: Icons.check_rounded,
          height: 48,
          onPressed: (_pendingFile == null || _savingRecord)
              ? null
              : _savePendingRecord,
        ),
        const SizedBox(height: 20),

        // Uploaded Records Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Uploaded Records',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<bool>(
                  value: _newestFirst,
                  isDense: true,
                  dropdownColor: AppColors.cardBackground,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  items: const [
                    DropdownMenuItem(value: true, child: Text('Latest First')),
                    DropdownMenuItem(value: false, child: Text('Oldest First')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _newestFirst = v);
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (mediaItems.isEmpty)
          const AppEmptyState(
            icon: Icons.photo_library_outlined,
            title: 'No physique records yet',
            subtitle:
                'Tap Add Photo or Add Video above to save private offline progress media.',
          )
        else
          ...mediaItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SavedMediaRow(
                media: item.media,
                entryDate: item.entryDate,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PhysiqueMediaViewerScreen(
                      media: item.media,
                      entryDate: item.entryDate,
                    ),
                  ),
                ),
                onDelete: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Record?'),
                      content: Text(
                        'Delete this ${item.media.mediaType == PhysiqueMediaType.video ? 'video' : 'photo'} from ${formatShortDateYmd(item.entryDate)}?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  await ref
                      .read(physiqueRepositoryProvider)
                      .deleteMedia(item.media);
                  ref.read(physiqueDataVersionProvider.notifier).state++;
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _BodyMetricTile extends StatelessWidget {
  const _BodyMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.primaryOrange),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 10.5,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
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

class _SymmetryCard extends StatelessWidget {
  const _SymmetryCard({required this.comparison, required this.unit});

  final SymmetryComparison comparison;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final maxVal = math.max(comparison.leftCm, comparison.rightCm);
    final leftRatio = maxVal > 0 ? comparison.leftCm / maxVal : 0.0;
    final rightRatio = maxVal > 0 ? comparison.rightCm / maxVal : 0.0;
    final diffDisplay = unit == 'in'
        ? (comparison.absDiffCm / 2.54).toStringAsFixed(2)
        : comparison.absDiffCm.toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                comparison.title,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '$diffDisplay $unit diff (${comparison.pctDiff.toStringAsFixed(1)}%)',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _barRow(
            'L',
            leftRatio,
            formatDisplayMeasurement(comparison.leftCm, unit),
            AppColors.info,
          ),
          const SizedBox(height: 5),
          _barRow(
            'R',
            rightRatio,
            formatDisplayMeasurement(comparison.rightCm, unit),
            AppColors.primaryOrange,
          ),
        ],
      ),
    );
  }

  Widget _barRow(String side, double ratio, String text, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(
            side,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.elevatedSurface,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 56,
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SavedMediaRow extends ConsumerWidget {
  const _SavedMediaRow({
    required this.media,
    required this.entryDate,
    required this.onTap,
    required this.onDelete,
  });

  final PhysiqueMedia media;
  final String entryDate;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  String _formatDuration(int? seconds) {
    if (seconds == null || seconds <= 0) return '';
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return ' · $m:$s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(physiqueRepositoryProvider);
    final rel = media.thumbnailPath?.isNotEmpty == true
        ? media.thumbnailPath!
        : media.localFilePath;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Row(
          children: [
            FutureBuilder<File>(
              future: repo.resolveRelativeFile(rel),
              builder: (_, snap) {
                final file = snap.data;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 48,
                    height: 38,
                    child:
                        (media.mediaType != PhysiqueMediaType.video &&
                            file != null &&
                            file.existsSync())
                        ? Image.file(file, fit: BoxFit.cover)
                        : Container(
                            color: AppColors.elevatedSurface,
                            child: Icon(
                              media.mediaType == PhysiqueMediaType.video
                                  ? Icons.play_arrow_rounded
                                  : Icons.photo_outlined,
                              color: AppColors.primaryOrange,
                              size: 20,
                            ),
                          ),
                  ),
                );
              },
            ),
            const SizedBox(width: 10),
            Icon(
              media.mediaType == PhysiqueMediaType.video
                  ? Icons.play_arrow_rounded
                  : Icons.photo_outlined,
              size: 17,
              color: AppColors.secondaryText,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                media.mediaType == PhysiqueMediaType.video
                    ? 'Video${_formatDuration(media.durationSeconds)}'
                    : 'Photo',
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              formatShortDateYmd(entryDate),
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.delete_outline,
                size: 18,
                color: AppColors.mutedText,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _MeasurementUnitToggle extends StatelessWidget {
  const _MeasurementUnitToggle({required this.unit, required this.onChanged});

  final String unit;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ['cm', 'in'].map((u) {
          final active = unit == u;
          return GestureDetector(
            onTap: () => onChanged(u),
            child: AnimatedContainer(
              duration: AppMotion.effective(context, AppMotion.smallTransition),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: active ? AppColors.primaryOrange : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                u,
                style: TextStyle(
                  color: active ? Colors.white : AppColors.secondaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
