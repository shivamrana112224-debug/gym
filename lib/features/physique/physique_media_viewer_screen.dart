import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/physique_models.dart';

/// Full-screen offline viewer for a physique photo (pinch-to-zoom) or video.
class PhysiqueMediaViewerScreen extends ConsumerStatefulWidget {
  const PhysiqueMediaViewerScreen({
    super.key,
    required this.media,
    required this.entryDate,
  });

  final PhysiqueMedia media;
  final String entryDate;

  @override
  ConsumerState<PhysiqueMediaViewerScreen> createState() =>
      _PhysiqueMediaViewerScreenState();
}

class _PhysiqueMediaViewerScreenState
    extends ConsumerState<PhysiqueMediaViewerScreen> {
  File? _file;
  VideoPlayerController? _videoController;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initMedia();
  }

  Future<void> _initMedia() async {
    try {
      final repo = ref.read(physiqueRepositoryProvider);
      final file = await repo.resolveRelativeFile(widget.media.localFilePath);
      if (!await file.exists()) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'Media file not found on device.';
          });
        }
        return;
      }

      if (widget.media.mediaType == PhysiqueMediaType.video) {
        final controller = VideoPlayerController.file(file);
        await controller.initialize();
        controller.addListener(() {
          if (mounted) setState(() {});
        });
        _videoController = controller;
      }

      if (mounted) {
        setState(() {
          _file = file;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to load media: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.85),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.media.poseType.label} • ${widget.media.mediaType == PhysiqueMediaType.video ? 'Video' : 'Photo'}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.entryDate,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              )
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.secondaryText),
                  ),
                ),
              )
            : widget.media.mediaType == PhysiqueMediaType.photo
            ? Center(
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 5.0,
                  child: Hero(
                    tag: 'physique_media_${widget.media.id}',
                    child: Image.file(_file!, fit: BoxFit.contain),
                  ),
                ),
              )
            : _buildVideoPlayer(),
      ),
    );
  }

  Widget _buildVideoPlayer() {
    final controller = _videoController!;
    final duration = controller.value.duration;
    final position = controller.value.position;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio == 0
                  ? 9 / 16
                  : controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
        ),
        Container(
          color: AppColors.secondaryBackground,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: AppColors.primaryOrange,
                  bufferedColor: AppColors.border,
                  backgroundColor: AppColors.cardBackground,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(position),
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      if (controller.value.isPlaying) {
                        controller.pause();
                      } else {
                        controller.play();
                      }
                    },
                    icon: Icon(
                      controller.value.isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      color: AppColors.primaryOrange,
                      size: 44,
                    ),
                  ),
                  Text(
                    _formatDuration(duration),
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
