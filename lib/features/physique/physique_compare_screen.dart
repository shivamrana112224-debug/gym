import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/physique_models.dart';

/// Side-by-side and interactive slider Before/After physique photo comparison.
class PhysiqueCompareScreen extends ConsumerStatefulWidget {
  const PhysiqueCompareScreen({super.key, required this.entries});

  final List<PhysiqueEntry> entries;

  @override
  ConsumerState<PhysiqueCompareScreen> createState() =>
      _PhysiqueCompareScreenState();
}

class _PhysiqueCompareScreenState extends ConsumerState<PhysiqueCompareScreen> {
  late PhysiqueEntry _beforeEntry;
  late PhysiqueEntry _afterEntry;
  PhysiquePoseType _pose = PhysiquePoseType.front;
  bool _sliderMode = false;
  double _sliderFraction = 0.5;
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    // Entries are sorted newest first; default before = oldest, after = newest.
    _afterEntry = widget.entries.first;
    _beforeEntry = widget.entries.length > 1
        ? widget.entries.last
        : widget.entries.first;
  }

  PhysiqueMedia? _mediaFor(PhysiqueEntry entry) {
    final matches = entry.media
        .where(
          (m) => m.mediaType == PhysiqueMediaType.photo && m.poseType == _pose,
        )
        .toList();
    return matches.isNotEmpty ? matches.last : null;
  }

  @override
  Widget build(BuildContext context) {
    final beforeMedia = _mediaFor(_beforeEntry);
    final afterMedia = _mediaFor(_afterEntry);

    final d1 = DateTime.tryParse(_beforeEntry.entryDate);
    final d2 = DateTime.tryParse(_afterEntry.entryDate);
    final elapsedDays = (d1 != null && d2 != null)
        ? d2.difference(d1).inDays.abs()
        : 0;
    final double? weightDelta =
        (_beforeEntry.bodyWeight != null && _afterEntry.bodyWeight != null)
        ? _afterEntry.bodyWeight! - _beforeEntry.bodyWeight!
        : null;

    return Scaffold(
      backgroundColor: _fullScreen ? Colors.black : AppColors.background,
      appBar: _fullScreen
          ? null
          : AppBar(
              title: const Text('Compare Progress'),
              actions: [
                IconButton(
                  icon: Icon(
                    _sliderMode ? Icons.view_column_outlined : Icons.compare,
                    color: AppColors.primaryOrange,
                  ),
                  tooltip: _sliderMode ? 'Side by Side' : 'Before/After Slider',
                  onPressed: () => setState(() => _sliderMode = !_sliderMode),
                ),
                IconButton(
                  icon: const Icon(Icons.fullscreen),
                  tooltip: 'Full Screen',
                  onPressed: () => setState(() => _fullScreen = true),
                ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (!_fullScreen) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _EntryDateDropdown(
                        label: 'Before',
                        value: _beforeEntry,
                        entries: widget.entries,
                        onChanged: (e) {
                          if (e != null) setState(() => _beforeEntry = e);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _EntryDateDropdown(
                        label: 'After',
                        value: _afterEntry,
                        entries: widget.entries,
                        onChanged: (e) {
                          if (e != null) setState(() => _afterEntry = e);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children:
                      [
                        PhysiquePoseType.front,
                        PhysiquePoseType.side,
                        PhysiquePoseType.back,
                      ].map((p) {
                        final selected = _pose == p;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Center(child: Text(p.label)),
                              selected: selected,
                              selectedColor: AppColors.primaryOrange,
                              onSelected: (_) => setState(() => _pose = p),
                            ),
                          ),
                        );
                      }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$elapsedDays days apart',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (weightDelta != null)
                        Text(
                          'Weight: ${weightDelta >= 0 ? '+' : ''}${weightDelta.toStringAsFixed(1)} kg',
                          style: TextStyle(
                            color: weightDelta >= 0
                                ? AppColors.primaryOrange
                                : AppColors.success,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      else
                        const Text(
                          'Weight N/A',
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Expanded(
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.all(_fullScreen ? 0 : 16),
                    child: _sliderMode
                        ? _buildSliderView(beforeMedia, afterMedia)
                        : _buildSideBySideView(beforeMedia, afterMedia),
                  ),
                  if (_fullScreen)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: FloatingActionButton.small(
                        backgroundColor: Colors.black.withValues(alpha: 0.7),
                        onPressed: () => setState(() => _fullScreen = false),
                        child: const Icon(
                          Icons.fullscreen_exit,
                          color: Colors.white,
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

  Widget _buildSideBySideView(PhysiqueMedia? before, PhysiqueMedia? after) {
    return Row(
      children: [
        Expanded(
          child: _ComparePhotoPane(
            label: 'Before (${_beforeEntry.entryDate})',
            media: before,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ComparePhotoPane(
            label: 'After (${_afterEntry.entryDate})',
            media: after,
          ),
        ),
      ],
    );
  }

  Widget _buildSliderView(PhysiqueMedia? before, PhysiqueMedia? after) {
    if (before == null || after == null) {
      return _buildSideBySideView(before, after);
    }
    final repo = ref.watch(physiqueRepositoryProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final splitX = w * _sliderFraction;

        return GestureDetector(
          onHorizontalDragUpdate: (details) {
            setState(() {
              _sliderFraction = ((_sliderFraction * w + details.delta.dx) / w)
                  .clamp(0.05, 0.95);
            });
          },
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<File>(
                  future: repo.resolveRelativeFile(after.localFilePath),
                  builder: (_, snap) => snap.hasData
                      ? Image.file(snap.data!, fit: BoxFit.contain)
                      : const SizedBox.shrink(),
                ),
                ClipRect(
                  clipper: _LeftSplitClipper(splitX),
                  child: FutureBuilder<File>(
                    future: repo.resolveRelativeFile(before.localFilePath),
                    builder: (_, snap) => snap.hasData
                        ? Image.file(snap.data!, fit: BoxFit.contain)
                        : const SizedBox.shrink(),
                  ),
                ),
                Positioned(
                  left: splitX - 1.5,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 3, color: AppColors.primaryOrange),
                ),
                Positioned(
                  left: splitX - 16,
                  top: h / 2 - 16,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryOrange,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.swap_horiz,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: _DateTag('Before: ${_beforeEntry.entryDate}'),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: _DateTag('After: ${_afterEntry.entryDate}'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LeftSplitClipper extends CustomClipper<Rect> {
  _LeftSplitClipper(this.width);
  final double width;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, size.height);

  @override
  bool shouldReclip(covariant _LeftSplitClipper oldClipper) =>
      oldClipper.width != width;
}

class _DateTag extends StatelessWidget {
  const _DateTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ComparePhotoPane extends ConsumerWidget {
  const _ComparePhotoPane({required this.label, required this.media});

  final String label;
  final PhysiqueMedia? media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(physiqueRepositoryProvider);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (media == null)
            const Center(
              child: Text(
                'No photo\nfor this pose',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
              ),
            )
          else
            FutureBuilder<File>(
              future: repo.resolveRelativeFile(media!.localFilePath),
              builder: (_, snap) {
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                }
                return Image.file(snap.data!, fit: BoxFit.contain);
              },
            ),
          Positioned(left: 8, right: 8, bottom: 8, child: _DateTag(label)),
        ],
      ),
    );
  }
}

class _EntryDateDropdown extends StatelessWidget {
  const _EntryDateDropdown({
    required this.label,
    required this.value,
    required this.entries,
    required this.onChanged,
  });

  final String label;
  final PhysiqueEntry value;
  final List<PhysiqueEntry> entries;
  final ValueChanged<PhysiqueEntry?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<PhysiqueEntry>(
          value: value,
          isExpanded: true,
          dropdownColor: AppColors.cardBackground,
          style: const TextStyle(color: AppColors.primaryText, fontSize: 12),
          items: entries.map((e) {
            final wt = e.bodyWeight != null
                ? ' (${e.bodyWeight!.toStringAsFixed(1)}kg)'
                : '';
            return DropdownMenuItem<PhysiqueEntry>(
              value: e,
              child: Text(
                '$label: ${e.entryDate}$wt',
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
