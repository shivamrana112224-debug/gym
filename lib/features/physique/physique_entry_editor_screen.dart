import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/physique_models.dart';
import '../../data/repositories/physique_repository.dart';
import 'physique_media_viewer_screen.dart';

/// Create or edit a weekly physique progress entry with optional weight,
/// body measurements, photos (Front/Side/Back/Other), videos, and notes.
class PhysiqueEntryEditorScreen extends ConsumerStatefulWidget {
  const PhysiqueEntryEditorScreen({super.key, this.existingEntry});

  final PhysiqueEntry? existingEntry;

  @override
  ConsumerState<PhysiqueEntryEditorScreen> createState() =>
      _PhysiqueEntryEditorScreenState();
}

class _PhysiqueEntryEditorScreenState
    extends ConsumerState<PhysiqueEntryEditorScreen> {
  final _picker = ImagePicker();
  late DateTime _selectedDate;
  late MeasurementUnit _unit;

  final _weightCtrl = TextEditingController();
  final _chestCtrl = TextEditingController();
  final _waistCtrl = TextEditingController();
  final _leftBicepsCtrl = TextEditingController();
  final _rightBicepsCtrl = TextEditingController();
  final _shouldersCtrl = TextEditingController();
  final _thighsCtrl = TextEditingController();
  final _calvesCtrl = TextEditingController();
  final _hipsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  PhysiqueEntry? _currentEntry;
  bool _saving = false;
  bool _measurementsExpanded = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existingEntry;
    _currentEntry = e;
    _selectedDate = e != null
        ? (DateTime.tryParse(e.entryDate) ?? DateTime.now())
        : DateTime.now();
    _unit = e?.measurementUnit ?? MeasurementUnit.cm;

    if (e != null) {
      _weightCtrl.text = _fmtNum(e.bodyWeight);
      _chestCtrl.text = _fmtNum(e.chest);
      _waistCtrl.text = _fmtNum(e.waist);
      _leftBicepsCtrl.text = _fmtNum(e.leftBiceps);
      _rightBicepsCtrl.text = _fmtNum(e.rightBiceps);
      _shouldersCtrl.text = _fmtNum(e.shoulders);
      _thighsCtrl.text = _fmtNum(e.thighs);
      _calvesCtrl.text = _fmtNum(e.calves);
      _hipsCtrl.text = _fmtNum(e.hips);
      _notesCtrl.text = e.notes;
      _measurementsExpanded =
          e.chest != null ||
          e.waist != null ||
          e.leftBiceps != null ||
          e.rightBiceps != null ||
          e.shoulders != null ||
          e.thighs != null ||
          e.calves != null ||
          e.hips != null;
    }
  }

  String _fmtNum(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  double? _parseNum(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t.replaceAll(',', '.'));
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _chestCtrl.dispose();
    _waistCtrl.dispose();
    _leftBicepsCtrl.dispose();
    _rightBicepsCtrl.dispose();
    _shouldersCtrl.dispose();
    _thighsCtrl.dispose();
    _calvesCtrl.dispose();
    _hipsCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<PhysiqueEntry> _ensureSavedEntry() async {
    final repo = ref.read(physiqueRepositoryProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final weekStart = PhysiqueRepository.weekStartFor(_selectedDate);
    final now = DateTime.now().toIso8601String();

    final entry = PhysiqueEntry(
      id: _currentEntry?.id,
      entryDate: dateStr,
      weekStartDate: weekStart,
      bodyWeight: _parseNum(_weightCtrl),
      chest: _parseNum(_chestCtrl),
      waist: _parseNum(_waistCtrl),
      leftBiceps: _parseNum(_leftBicepsCtrl),
      rightBiceps: _parseNum(_rightBicepsCtrl),
      shoulders: _parseNum(_shouldersCtrl),
      thighs: _parseNum(_thighsCtrl),
      calves: _parseNum(_calvesCtrl),
      hips: _parseNum(_hipsCtrl),
      measurementUnit: _unit,
      notes: _notesCtrl.text.trim(),
      createdAt: _currentEntry?.createdAt ?? now,
      updatedAt: now,
      media: _currentEntry?.media ?? const [],
    );

    final saved = await repo.saveEntry(entry);
    final refreshed = await repo.getEntryById(saved.id!);
    _currentEntry = refreshed ?? saved;
    ref.read(physiqueDataVersionProvider.notifier).state++;
    return _currentEntry!;
  }

  Future<void> _saveAndClose() async {
    setState(() => _saving = true);
    try {
      await _ensureSavedEntry();
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhoto(PhysiquePoseType pose, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 92);
      if (picked == null) return;
      setState(() => _saving = true);
      final entry = await _ensureSavedEntry();
      final repo = ref.read(physiqueRepositoryProvider);
      await repo.addPhoto(
        entryId: entry.id!,
        sourceFile: File(picked.path),
        poseType: pose,
      );
      final refreshed = await repo.getEntryById(entry.id!);
      if (mounted) {
        setState(() {
          _currentEntry = refreshed;
          _saving = false;
        });
        ref.read(physiqueDataVersionProvider.notifier).state++;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add photo: $e')));
      }
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    try {
      final picked = await _picker.pickVideo(source: source);
      if (picked == null) return;
      setState(() => _saving = true);
      final entry = await _ensureSavedEntry();
      final repo = ref.read(physiqueRepositoryProvider);
      await repo.addVideo(
        entryId: entry.id!,
        sourceFile: File(picked.path),
        poseType: PhysiquePoseType.other,
      );
      final refreshed = await repo.getEntryById(entry.id!);
      if (mounted) {
        setState(() {
          _currentEntry = refreshed;
          _saving = false;
        });
        ref.read(physiqueDataVersionProvider.notifier).state++;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add video: $e')));
      }
    }
  }

  void _showMediaSourceSheet({
    required PhysiquePoseType pose,
    required bool isVideo,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(
              isVideo ? 'Add Progress Video' : '${pose.label} Photo',
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primaryOrange,
              ),
              title: Text(
                isVideo ? 'Choose Video from Gallery' : 'Choose from Gallery',
              ),
              onTap: () {
                Navigator.pop(ctx);
                if (isVideo) {
                  _pickVideo(ImageSource.gallery);
                } else {
                  _pickPhoto(pose, ImageSource.gallery);
                }
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: AppColors.primaryOrange,
              ),
              title: Text(
                isVideo ? 'Record Video with Camera' : 'Take Photo with Camera',
              ),
              onTap: () {
                Navigator.pop(ctx);
                if (isVideo) {
                  _pickVideo(ImageSource.camera);
                } else {
                  _pickPhoto(pose, ImageSource.camera);
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteMedia(PhysiqueMedia media) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Delete Media?'),
        content: const Text(
          'This will permanently delete this file from private local storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.push),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final repo = ref.read(physiqueRepositoryProvider);
    await repo.deleteMedia(media);
    if (_currentEntry?.id != null) {
      final refreshed = await repo.getEntryById(_currentEntry!.id!);
      if (mounted) setState(() => _currentEntry = refreshed);
    }
    ref.read(physiqueDataVersionProvider.notifier).state++;
  }

  Future<void> _deleteEntry() async {
    if (_currentEntry?.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Delete Weekly Entry?'),
        content: const Text(
          'All photos, videos, weight, and measurements for this entry will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.push),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ref.read(physiqueRepositoryProvider).deleteEntry(_currentEntry!.id!);
    ref.read(physiqueDataVersionProvider.notifier).state++;
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final media = _currentEntry?.media ?? const <PhysiqueMedia>[];
    final photos = media
        .where((m) => m.mediaType == PhysiqueMediaType.photo)
        .toList();
    final videos = media
        .where((m) => m.mediaType == PhysiqueMediaType.video)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.existingEntry == null
              ? 'New Physique Entry'
              : 'Edit Physique Entry',
        ),
        actions: [
          if (_currentEntry?.id != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.push),
              onPressed: _saving ? null : _deleteEntry,
              tooltip: 'Delete Entry',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildDateAndWeightCard(),
                  const SizedBox(height: 16),
                  _buildPhotosSection(photos),
                  const SizedBox(height: 16),
                  _buildVideosSection(videos),
                  const SizedBox(height: 16),
                  _buildMeasurementsCard(),
                  const SizedBox(height: 16),
                  _buildNotesCard(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: AppColors.secondaryBackground,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveAndClose,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save Entry'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateAndWeightCard() {
    return Container(
      padding: const EdgeInsets.all(16),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recording Date',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('EEE, MMM d, yyyy').format(_selectedDate),
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                  }
                },
                icon: const Icon(Icons.calendar_today, size: 16),
                label: const Text('Change'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _weightCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
            decoration: const InputDecoration(
              labelText: 'Body Weight (kg) — optional',
              hintText: 'e.g. 72.5',
              prefixIcon: Icon(
                Icons.monitor_weight_outlined,
                color: AppColors.primaryOrange,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosSection(List<PhysiqueMedia> photos) {
    final poses = [
      PhysiquePoseType.front,
      PhysiquePoseType.side,
      PhysiquePoseType.back,
      PhysiquePoseType.other,
    ];

    return Container(
      padding: const EdgeInsets.all(16),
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
              const Icon(
                Icons.photo_camera_outlined,
                color: AppColors.primaryOrange,
                size: 18,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Physique Photos (Optional)',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${photos.length} saved',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.05,
            children: poses.map((pose) {
              final existing = photos.where((m) => m.poseType == pose).toList();
              final latest = existing.isNotEmpty ? existing.last : null;
              return _PoseSlotCard(
                pose: pose,
                media: latest,
                extraCount: existing.length > 1 ? existing.length - 1 : 0,
                onAdd: () => _showMediaSourceSheet(pose: pose, isVideo: false),
                onView: latest == null
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PhysiqueMediaViewerScreen(
                            media: latest,
                            entryDate: DateFormat(
                              'MMM d, yyyy',
                            ).format(_selectedDate),
                          ),
                        ),
                      ),
                onDelete: latest == null ? null : () => _deleteMedia(latest),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildVideosSection(List<PhysiqueMedia> videos) {
    return Container(
      padding: const EdgeInsets.all(16),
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
              const Icon(
                Icons.videocam_outlined,
                color: AppColors.dropSet,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Progress Videos (Optional)',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showMediaSourceSheet(
                  pose: PhysiquePoseType.other,
                  isVideo: true,
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Video'),
              ),
            ],
          ),
          if (videos.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'No videos attached for this entry.',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
              ),
            )
          else
            ...videos.map(
              (v) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.dropSet.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: AppColors.dropSet,
                  ),
                ),
                title: Text(
                  'Posing Video (${(v.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB)',
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.secondaryText,
                    size: 20,
                  ),
                  onPressed: () => _deleteMedia(v),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PhysiqueMediaViewerScreen(
                      media: v,
                      entryDate: DateFormat(
                        'MMM d, yyyy',
                      ).format(_selectedDate),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMeasurementsCard() {
    final unitStr = _unit.label;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () =>
                setState(() => _measurementsExpanded = !_measurementsExpanded),
            child: Row(
              children: [
                const Icon(
                  Icons.straighten,
                  color: AppColors.success,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Body Measurements (Optional)',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  _measurementsExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: AppColors.secondaryText,
                ),
              ],
            ),
          ),
          if (_measurementsExpanded) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  'Unit:',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 12),
                ChoiceChip(
                  label: const Text('cm'),
                  selected: _unit == MeasurementUnit.cm,
                  onSelected: (_) => setState(() => _unit = MeasurementUnit.cm),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('in'),
                  selected: _unit == MeasurementUnit.inch,
                  onSelected: (_) =>
                      setState(() => _unit = MeasurementUnit.inch),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _measureRow(
              'Chest ($unitStr)',
              _chestCtrl,
              'Waist ($unitStr)',
              _waistCtrl,
            ),
            const SizedBox(height: 10),
            _measureRow(
              'Left Biceps ($unitStr)',
              _leftBicepsCtrl,
              'Right Biceps ($unitStr)',
              _rightBicepsCtrl,
            ),
            const SizedBox(height: 10),
            _measureRow(
              'Shoulders ($unitStr)',
              _shouldersCtrl,
              'Thighs ($unitStr)',
              _thighsCtrl,
            ),
            const SizedBox(height: 10),
            _measureRow(
              'Calves ($unitStr)',
              _calvesCtrl,
              'Hips ($unitStr)',
              _hipsCtrl,
            ),
          ],
        ],
      ),
    );
  }

  Widget _measureRow(
    String label1,
    TextEditingController c1,
    String label2,
    TextEditingController c2,
  ) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: c1,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: c2,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label2),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _notesCtrl,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Personal Notes (Optional)',
          hintText: 'Lighting, pump, sleep, diet notes...',
        ),
      ),
    );
  }
}

class _PoseSlotCard extends ConsumerWidget {
  const _PoseSlotCard({
    required this.pose,
    required this.media,
    required this.extraCount,
    required this.onAdd,
    required this.onView,
    required this.onDelete,
  });

  final PhysiquePoseType pose;
  final PhysiqueMedia? media;
  final int extraCount;
  final VoidCallback onAdd;
  final VoidCallback? onView;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(physiqueRepositoryProvider);

    return InkWell(
      onTap: media != null ? onView : onAdd,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.secondaryBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: media != null
                ? AppColors.primaryOrange.withValues(alpha: 0.45)
                : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: media == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_a_photo_outlined,
                    color: AppColors.primaryOrange,
                    size: 26,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    pose.label,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Text(
                    'Tap to add',
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  ),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  FutureBuilder<File>(
                    future: repo.resolveRelativeFile(
                      media!.thumbnailPath ?? media!.localFilePath,
                    ),
                    builder: (_, snap) {
                      if (!snap.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        );
                      }
                      return Image.file(snap.data!, fit: BoxFit.cover);
                    },
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        extraCount > 0
                            ? '${pose.label} (+$extraCount)'
                            : pose.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniIconBtn(
                          icon: Icons.add_a_photo_outlined,
                          onTap: onAdd,
                        ),
                        const SizedBox(width: 4),
                        _MiniIconBtn(
                          icon: Icons.delete_outline,
                          onTap: onDelete!,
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

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 15),
      ),
    );
  }
}
