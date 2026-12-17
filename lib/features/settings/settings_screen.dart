import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/physique_repository.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;
  bool _usePassword = false;
  final _passwordCtrl = TextEditingController();

  // Selected restore file state
  File? _selectedBackupFile;
  String? _selectedFileName;
  CompleteBackupInfo? _selectedBackupInfo;
  String? _restorePassword;

  // Dynamic storage stats
  StorageUsageInfo? _storageInfo;
  int _dbSizeBytes = 0;

  @override
  void initState() {
    super.initState();
    _refreshStorage();
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshStorage() async {
    try {
      final physiqueRepo = ref.read(physiqueRepositoryProvider);
      final info = await physiqueRepo.getStorageUsage();
      final dbPath = await ref.read(databaseHelperProvider).getDatabasePath();
      final dbFile = File(dbPath);
      final dbSize = await dbFile.exists() ? await dbFile.length() : 0;
      if (mounted) {
        setState(() {
          _storageInfo = info;
          _dbSizeBytes = dbSize;
        });
      }
    } catch (_) {}
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _downloadCompleteBackup() async {
    if (_busy) return;
    final password = _usePassword ? _passwordCtrl.text.trim() : null;
    if (_usePassword && (password == null || password.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a backup password or turn off encryption.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    String stage = 'Preparing database...';
    double progress = 0.05;
    String detail = '';
    StateSetter? dialogSetState;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          dialogSetState = setDlgState;
          return AlertDialog(
            backgroundColor: AppColors.cardBackground,
            title: const Text('Creating Complete Backup'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stage,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppColors.elevatedSurface,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primaryOrange,
                    ),
                  ),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );

    File? tempOut;
    try {
      final tmpDir = await getTemporaryDirectory();
      final stamp = DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now());
      final fileName = 'Fitness_Backup_$stamp.pplbackup';
      tempOut = File(p.join(tmpDir.path, fileName));

      await ref
          .read(backupRepositoryProvider)
          .exportCompleteBackup(
            physiqueRepo: ref.read(physiqueRepositoryProvider),
            outputFile: tempOut,
            password: password,
            onProgress: (s, pVal, d) {
              stage = s;
              progress = pVal;
              detail = d;
              dialogSetState?.call(() {});
            },
          );

      final bytes = await tempOut.readAsBytes();
      final totalSizeStr = _formatBytes(bytes.length);

      if (mounted) Navigator.of(context, rootNavigator: true).pop();

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Complete Backup (.pplbackup)',
        fileName: fileName,
        type: FileType.any,
        bytes: bytes,
      );

      if (savedPath == null) {
        // User cancelled native save picker — offer Share sheet fallback on iOS/Android
        final box = context.mounted
            ? context.findRenderObject() as RenderBox?
            : null;
        final res = await Share.shareXFiles(
          [XFile(tempOut.path)],
          text: 'PPL Tracker Complete Offline Backup ($fileName)',
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        );
        if (res.status == ShareResultStatus.dismissed) {
          return;
        }
      }

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success),
              SizedBox(width: 8),
              Expanded(child: Text('Backup Saved')),
            ],
          ),
          content: Text(
            'Complete backup saved successfully. All your workouts, nutrition, measurements, photos, videos and settings have been included.\n\n'
            'File: $fileName\n'
            'Size: $totalSizeStr'
            '${password == null ? '\n\nNote: This unencrypted archive contains your private photos, videos, and fitness records.' : ''}',
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Backup failed: $e')));
      }
    } finally {
      if (tempOut != null && await tempOut.exists()) {
        try {
          await tempOut.delete();
        } catch (_) {}
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _browseBackupFile() async {
    if (_busy) return;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: false,
      );
      if (picked == null || picked.files.isEmpty) return;
      final pf = picked.files.single;
      if (pf.path == null) return;

      final file = File(pf.path!);
      final repo = ref.read(backupRepositoryProvider);
      var info = await repo.inspectBackupFile(file);
      String? pwd;

      if (info.isEncrypted && mounted) {
        pwd = await _promptPasswordDialog();
        if (pwd == null || pwd.isEmpty) return;
        info = await repo.inspectBackupFile(file, password: pwd);
      }

      if (!mounted) return;
      if (!info.isValid) {
        setState(() {
          _selectedBackupFile = null;
          _selectedFileName = null;
          _selectedBackupInfo = null;
          _restorePassword = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              info.errorMessage ?? 'Selected file is not a valid backup.',
            ),
          ),
        );
        return;
      }

      setState(() {
        _selectedBackupFile = file;
        _selectedFileName = pf.name;
        _selectedBackupInfo = info;
        _restorePassword = pwd;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not inspect file: $e')));
    }
  }

  Future<String?> _promptPasswordDialog() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Encrypted Backup'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Backup Password',
            hintText: 'Enter password to unlock',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreSelectedBackup() async {
    if (_busy || _selectedBackupFile == null || _selectedBackupInfo == null) {
      return;
    }

    final info = _selectedBackupInfo!;
    final legacyWarning = (info.format == 'db' || info.format == 'json')
        ? '\n\nWarning: This older ${info.format.toUpperCase()} backup does not include physique photos or videos.'
        : '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Restore Backup?'),
        content: Text(
          'Restoring this backup will replace your current application data with the data contained in the selected backup, including workouts, nutrition, body measurements, photos, videos and settings. Do you want to continue?$legacyWarning',
          style: const TextStyle(
            color: AppColors.secondaryText,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore Backup'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    String stage = 'Validating backup...';
    double progress = 0.1;
    StateSetter? dlgSetState;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          dlgSetState = setDlgState;
          return AlertDialog(
            backgroundColor: AppColors.cardBackground,
            title: const Text('Restoring Backup'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stage,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppColors.elevatedSurface,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    try {
      final result = await ref
          .read(backupRepositoryProvider)
          .restoreCompleteBackup(
            backupFile: _selectedBackupFile!,
            physiqueRepo: ref.read(physiqueRepositoryProvider),
            password: _restorePassword,
            onProgress: (s, pVal) {
              stage = s;
              progress = pVal;
              dlgSetState?.call(() {});
            },
          );

      // Refresh every app provider
      ref.read(workoutDataVersionProvider.notifier).state++;
      ref.read(planDataVersionProvider.notifier).state++;
      ref.read(nutritionDataVersionProvider.notifier).state++;
      ref.read(bodyDataVersionProvider.notifier).state++;
      ref.read(physiqueDataVersionProvider.notifier).state++;
      await _refreshStorage();

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Restore failed (original data preserved): $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cleanUnused() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final beforeTotal = (_storageInfo?.totalBytes ?? 0);
      final removedCount = await ref
          .read(physiqueRepositoryProvider)
          .cleanupUnusedMediaFiles();

      // Also clean leftover temporary backup/restore files
      int tempFreed = 0;
      final tmpDir = await getTemporaryDirectory();
      if (await tmpDir.exists()) {
        await for (final entity in tmpDir.list()) {
          if (entity is File &&
              (entity.path.endsWith('.pplbackup') ||
                  entity.path.endsWith('.db'))) {
            tempFreed += await entity.length();
            await entity.delete();
          }
        }
      }

      await _refreshStorage();
      final afterTotal = _storageInfo?.totalBytes ?? 0;
      final freed = (beforeTotal - afterTotal).clamp(0, 1 << 30) + tempFreed;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cleaned $removedCount unused files (${_formatBytes(freed)} recovered).',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePhotosAndVideos() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Delete All Photos & Videos?'),
        content: const Text(
          'All locally saved physique photos and videos will be permanently deleted from the application.\n\n'
          'Your workout history, nutrition history, body measurements, weight history, workout plans, and exported backup files will NOT be deleted.',
          style: TextStyle(
            color: AppColors.secondaryText,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Media'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(physiqueRepositoryProvider).deleteAllPhysiqueData();
      ref.read(physiqueDataVersionProvider.notifier).state++;
      await _refreshStorage();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All local physique photos and videos deleted.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photosBytes = _storageInfo?.physiquePhotosBytes ?? 0;
    final videosBytes = _storageInfo?.physiqueVideosBytes ?? 0;
    final thumbsBytes = _storageInfo?.physiqueThumbnailsBytes ?? 0;
    final totalBytes = _dbSizeBytes + photosBytes + videosBytes + thumbsBytes;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings & Backup',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Manage your complete data backup, restore and storage.',
              style: TextStyle(
                color: AppColors.secondaryText,
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            // 1. Download Backup (Full)
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _sectionIcon(
                        Icons.download_rounded,
                        AppColors.primaryOrange,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Download Backup (Full)',
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Create a complete offline backup of all your data.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Row(
                    children: [
                      Expanded(child: _ChecklistItem('Workouts & Sets')),
                      SizedBox(width: 8),
                      Expanded(child: _ChecklistItem('Body Weight & Records')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Expanded(child: _ChecklistItem('Nutrition & Water')),
                      SizedBox(width: 8),
                      Expanded(child: _ChecklistItem('Photos & Videos')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Expanded(child: _ChecklistItem('Body Measurements')),
                      SizedBox(width: 8),
                      Expanded(
                        child: _ChecklistItem('Workout Plans & Settings'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => setState(() => _usePassword = !_usePassword),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            _usePassword
                                ? Icons.lock_rounded
                                : Icons.lock_open_rounded,
                            size: 15,
                            color: _usePassword
                                ? AppColors.primaryOrange
                                : AppColors.mutedText,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _usePassword
                                  ? 'Password protection enabled'
                                  : 'Add optional password protection',
                              style: TextStyle(
                                color: _usePassword
                                    ? AppColors.primaryOrange
                                    : AppColors.secondaryText,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: _usePassword,
                            activeThumbColor: AppColors.primaryOrange,
                            onChanged: (v) => setState(() => _usePassword = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_usePassword) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Backup Password',
                        hintText: 'Encrypt .pplbackup archive',
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  PrimaryBlueButton(
                    label: 'Download Complete Backup',
                    icon: Icons.download_rounded,
                    height: 48,
                    onPressed: _busy ? null : _downloadCompleteBackup,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. Upload & Restore Backup
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _sectionIcon(Icons.upload_rounded, AppColors.success),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Upload & Restore Backup',
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Restore your complete data from a previously created backup file.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.inputBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border, width: 0.85),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.storage_rounded,
                          size: 18,
                          color: AppColors.secondaryText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedFileName ??
                                'Select backup file (.pplbackup)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _selectedFileName != null
                                  ? AppColors.primaryText
                                  : AppColors.mutedText,
                              fontSize: 13,
                              fontWeight: _selectedFileName != null
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _busy ? null : _browseBackupFile,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          child: const Text(
                            'Browse',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_selectedBackupInfo != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.inputBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Size: ${_formatBytes(_selectedBackupInfo!.fileSizeBytes)}'
                            '${_selectedBackupInfo!.appVersion != null ? ' · App ${_selectedBackupInfo!.appVersion}' : ''}',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_selectedBackupInfo!.createdAt != null)
                            Text(
                              'Created: ${_formatIso(_selectedBackupInfo!.createdAt!)}',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11.5,
                              ),
                            ),
                          Text(
                            _selectedBackupInfo!.format == 'pplbackup'
                                ? 'Media: ${_selectedBackupInfo!.photoCount} photos · ${_selectedBackupInfo!.videoCount} videos'
                                : 'Legacy ${_selectedBackupInfo!.format.toUpperCase()} backup (no photos/videos)',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  PrimaryBlueButton(
                    label: 'Restore from Backup',
                    icon: Icons.refresh_rounded,
                    height: 48,
                    onPressed: (_busy || _selectedBackupFile == null)
                        ? null
                        : _restoreSelectedBackup,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. Storage Management
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _sectionIcon(
                        Icons.storage_rounded,
                        AppColors.primaryOrange,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Storage Management',
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'View app storage usage and manage local data.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _storageRow(
                    Icons.storage_outlined,
                    'App Database (Workouts, Nutrition, etc.)',
                    _formatBytes(_dbSizeBytes),
                  ),
                  const SizedBox(height: 8),
                  _storageRow(
                    Icons.photo_outlined,
                    'Photos',
                    _formatBytes(photosBytes + thumbsBytes),
                  ),
                  const SizedBox(height: 8),
                  _storageRow(
                    Icons.videocam_outlined,
                    'Videos',
                    _formatBytes(videosBytes),
                  ),
                  const Divider(height: 20, color: AppColors.border),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Local Storage',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _formatBytes(totalBytes),
                        style: const TextStyle(
                          color: AppColors.primaryOrange,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _cleanUnused,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          icon: const Icon(
                            Icons.cleaning_services_outlined,
                            size: 16,
                          ),
                          label: const Text('Clean Unused'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _deletePhotosAndVideos,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            foregroundColor: AppColors.error,
                            side: BorderSide(
                              color: AppColors.error.withValues(alpha: 0.65),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 17),
                          label: const Text(
                            'Delete Photos & Videos',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatIso(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('MMM d, yyyy · HH:mm').format(dt.toLocal());
  }

  Widget _sectionIcon(IconData icon, Color accent) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Icon(icon, color: accent, size: 22),
    );
  }

  Widget _storageRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppColors.secondaryText),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 13,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.primaryText,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ChecklistItem extends StatelessWidget {
  const _ChecklistItem(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: const BoxDecoration(
            color: AppColors.primaryOrange,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, size: 12, color: Colors.black),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
