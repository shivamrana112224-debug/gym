import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/physique_repository.dart';
import '../plan/manage_plans_screen.dart';
import '../reports/combined_report_center_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _exportJson() async {
    setState(() => _busy = true);
    try {
      final jsonStr = await ref.read(backupRepositoryProvider).exportToJson();
      final bytes = utf8.encode(jsonStr);
      final fileName =
          'ppl_tracker_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Export PPL Tracker JSON Backup',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );

      String? finalPath = savedPath;
      if (finalPath == null) {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, fileName));
        await file.writeAsBytes(bytes);
        finalPath = file.path;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('JSON backup saved: $finalPath')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCsv() async {
    setState(() => _busy = true);
    try {
      final csvStr = await ref.read(backupRepositoryProvider).exportToCsv();
      final bytes = utf8.encode(csvStr);
      final fileName =
          'ppl_tracker_history_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv';

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Workout History CSV',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['csv'],
        bytes: bytes,
      );

      String? finalPath = savedPath;
      if (finalPath == null) {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, fileName));
        await file.writeAsBytes(bytes);
        finalPath = file.path;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV exported: $finalPath')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV export failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importJson() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final file = picked.files.first;
      final raw = file.bytes != null
          ? utf8.decode(file.bytes!)
          : await File(file.path!).readAsString();

      final backupRepo = ref.read(backupRepositoryProvider);
      final preview = backupRepo.validateBackupJson(raw);

      if (!mounted) return;
      final mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Backup?'),
          content: Text(
            'Found ${preview.sessionCount} workout sessions, ${preview.setCount} working sets, and ${preview.dropSetCount} drop sets.\n\nChoose whether to merge (skipping duplicates) or replace all existing workout records.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'merge'),
              child: const Text('Merge'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.push),
              onPressed: () => Navigator.pop(ctx, 'replace'),
              child: const Text('Replace All'),
            ),
          ],
        ),
      );

      if (mode == 'merge' || mode == 'replace') {
        final result = await backupRepo.importFromJson(
          raw,
          replaceExisting: mode == 'replace',
        );
        ref.read(workoutDataVersionProvider.notifier).state++;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${result.importedSessions} sessions (${result.skippedDuplicates} duplicates skipped).',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Import failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hapticsAsync = ref.watch(hapticsEnabledProvider);
    final haptics = hapticsAsync.valueOrNull ?? true;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Settings & Backup')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: SwitchListTile.adaptive(
                title: const Text('Haptic Feedback'),
                subtitle: const Text(
                  'Vibrate lightly when marking sets complete',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
                value: haptics,
                onChanged: (val) async {
                  await ref
                      .read(workoutRepositoryProvider)
                      .setSetting('haptics_enabled', val ? 'true' : 'false');
                  ref.read(workoutDataVersionProvider.notifier).state++;
                },
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Local Backup & Export',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.download_outlined,
                      color: AppColors.secondaryBlue,
                    ),
                    title: const Text('Export Complete Backup (JSON)'),
                    subtitle: const Text(
                      'Save all sessions, sets & drop sets to local Files',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _exportJson,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.table_chart_outlined,
                      color: AppColors.secondaryBlue,
                    ),
                    title: const Text('Export Workout History (CSV)'),
                    subtitle: const Text(
                      'Spreadsheet-friendly log of all completed sets',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _exportCsv,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.summarize_outlined,
                      color: AppColors.primaryOrange,
                    ),
                    title: const Text('Combined Reports & Export'),
                    subtitle: const Text(
                      'Generate offline PDF, Excel (.xlsx) & CSV reports',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CombinedReportCenterScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.tune_rounded,
                      color: AppColors.primaryOrange,
                    ),
                    title: const Text('Manage & Restore Workout Plans'),
                    subtitle: const Text(
                      'Customize plans or restore Default 6-Day PPL',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ManagePlansScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.storage_rounded,
                      color: AppColors.primaryOrange,
                    ),
                    title: const Text('Backup Database File (.db)'),
                    subtitle: const Text(
                      'Export ppl_tracker.db before uninstalling or switching phones',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _exportRawDb,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.restore_page_outlined,
                      color: AppColors.success,
                    ),
                    title: const Text('Replace Database from Backup (.db)'),
                    subtitle: const Text(
                      'Upload a saved ppl_tracker.db to restore all data after reinstall',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _replaceRawDb,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.upload_file_outlined,
                      color: AppColors.primaryBlue,
                    ),
                    title: const Text('Restore from Local JSON Backup'),
                    subtitle: const Text(
                      'Validate & merge or replace local records',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _importJson,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.enhanced_encryption_outlined,
                      color: AppColors.primaryOrange,
                    ),
                    title: const Text('Selective / Encrypted Backup (ZIP)'),
                    subtitle: const Text(
                      'Optionally include body measurements, photos & videos',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _exportSelectiveZip,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  ListTile(
                    leading: const Icon(
                      Icons.folder_zip_outlined,
                      color: AppColors.success,
                    ),
                    title: const Text('Restore from Selective ZIP Backup'),
                    subtitle: const Text(
                      'Supports plain and password-encrypted .pplbackup files',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: _busy ? null : _importSelectiveZip,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildPhysiquePrivacySection(),
            const SizedBox(height: 16),
            _buildStorageManagementSection(),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.secondaryBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Offline Privacy Guarantee',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'All workout records and physique media are stored locally in private app storage on your device, excluded from automatic iCloud backup. No internet, accounts, analytics, or external servers are used. You are responsible for protecting any exported backup files.',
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
      ),
    );
  }

  Widget _buildPhysiquePrivacySection() {
    final lockEnabled =
        ref.watch(physiqueBiometricLockProvider).valueOrNull ?? false;
    final privacyMode =
        ref.watch(physiquePrivacyModeProvider).valueOrNull ?? false;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          SwitchListTile(
            title: const Text('Biometric Lock (Physique Journal)'),
            subtitle: const Text(
              'Require Face ID, Touch ID, or device PIN to open Physique Progress',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
            ),
            value: lockEnabled,
            activeThumbColor: AppColors.primaryOrange,
            onChanged: (v) async {
              await ref
                  .read(databaseHelperProvider)
                  .setSetting('physique_biometric_lock', v ? 'true' : 'false');
              if (!v) {
                ref.read(physiqueSessionUnlockedProvider.notifier).state = true;
              } else {
                ref.read(physiqueSessionUnlockedProvider.notifier).state =
                    false;
              }
              ref.read(physiqueDataVersionProvider.notifier).state++;
            },
          ),
          const Divider(height: 1, color: AppColors.border),
          SwitchListTile(
            title: const Text('Privacy Blur Mode'),
            subtitle: const Text(
              'Blur physique photo thumbnails in the timeline until opened',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
            ),
            value: privacyMode,
            activeThumbColor: AppColors.primaryOrange,
            onChanged: (v) async {
              await ref
                  .read(databaseHelperProvider)
                  .setSetting('physique_privacy_mode', v ? 'true' : 'false');
              ref.read(physiqueDataVersionProvider.notifier).state++;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStorageManagementSection() {
    final usageAsync = ref.watch(storageUsageProvider);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: usageAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Text('Storage info error: $e'),
        data: (usage) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Storage Management',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _storageRow('Workout & App Database', usage.workoutDbBytes),
            _storageRow('Physique Photos', usage.physiquePhotosBytes),
            _storageRow('Physique Videos', usage.physiqueVideosBytes),
            const Divider(color: AppColors.border),
            _storageRow('Total Local Storage', usage.totalBytes, bold: true),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _cleanupUnusedMedia,
                    child: const Text('Clean Unused'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.push,
                      side: const BorderSide(color: AppColors.push),
                    ),
                    onPressed: _busy ? null : _deleteAllPhysiqueData,
                    child: const Text('Delete Physique'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _storageRow(String label, int bytes, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: bold ? AppColors.primaryText : AppColors.secondaryText,
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
          Text(
            StorageUsageInfo.formatBytes(bytes),
            style: TextStyle(
              color: bold ? AppColors.primaryOrange : AppColors.primaryText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _cleanupUnusedMedia() async {
    setState(() => _busy = true);
    try {
      final removed = await ref
          .read(physiqueRepositoryProvider)
          .cleanupUnusedMediaFiles();
      ref.read(physiqueDataVersionProvider.notifier).state++;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed $removed unused media files.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAllPhysiqueData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Delete All Physique Data?'),
        content: const Text(
          'This permanently deletes all physique entries, body measurements, photos, and videos from this device. Workout history will NOT be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.push),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(physiqueRepositoryProvider).deleteAllPhysiqueData();
      ref.read(physiqueDataVersionProvider.notifier).state++;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All private physique data deleted.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportSelectiveZip() async {
    var includeWorkouts = true;
    var includeMeasurements = true;
    var includePhotos = false;
    var includeVideos = false;
    final passCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: const Text('Selective Offline Backup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Workout History'),
                  value: includeWorkouts,
                  onChanged: (v) => setDialogState(() => includeWorkouts = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Body Measurements'),
                  value: includeMeasurements,
                  onChanged: (v) =>
                      setDialogState(() => includeMeasurements = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Physique Photos'),
                  value: includePhotos,
                  onChanged: (v) => setDialogState(() => includePhotos = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Physique Videos'),
                  value: includeVideos,
                  onChanged: (v) => setDialogState(() => includeVideos = v),
                ),
                if (includePhotos || includeVideos)
                  Container(
                    margin: const EdgeInsets.only(top: 6, bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.push.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.push.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Text(
                      'Warning: Exported backup will contain private physique media. Set a password below to encrypt it.',
                      style: TextStyle(color: AppColors.push, fontSize: 12),
                    ),
                  ),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Backup Password (optional, recommended)',
                    hintText: 'Leave blank for unencrypted ZIP',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Export'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final options = BackupOptions(
        includeWorkoutHistory: includeWorkouts,
        includeBodyMeasurements: includeMeasurements,
        includePhysiquePhotos: includePhotos,
        includePhysiqueVideos: includeVideos,
        password: passCtrl.text,
      );
      final bytes = await ref
          .read(backupRepositoryProvider)
          .exportSelectiveBackupZip(
            options: options,
            physiqueRepo: ref.read(physiqueRepositoryProvider),
          );

      final ext = (passCtrl.text.trim().isNotEmpty) ? 'pplbackup' : 'zip';
      final fileName =
          'ppl_selective_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.$ext';

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Selective Backup',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [ext],
        bytes: bytes,
      );

      String? finalPath = savedPath;
      if (finalPath == null) {
        final dir = await getApplicationDocumentsDirectory();
        final file = File(p.join(dir.path, fileName));
        await file.writeAsBytes(bytes);
        finalPath = file.path;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Backup saved: $finalPath')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Selective export failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importSelectiveZip() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final pf = picked.files.single;
      Uint8List? bytes = pf.bytes;
      if (bytes == null && pf.path != null) {
        bytes = await File(pf.path!).readAsBytes();
      }
      if (bytes == null) return;

      String? password;
      if (BackupRepository.isEncryptedBackupBytes(bytes)) {
        if (!mounted) return;
        final passCtrl = TextEditingController();
        password = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.cardBackground,
            title: const Text('Enter Backup Password'),
            content: TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, passCtrl.text),
                child: const Text('Decrypt & Restore'),
              ),
            ],
          ),
        );
        if (password == null) return;
      }

      if (!mounted) return;
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: const Text('Restore Selective Backup'),
          content: const Text(
            'Merge with existing data or replace all existing records?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Merge'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.push),
              child: const Text('Replace All'),
            ),
          ],
        ),
      );
      if (replace == null) return;

      final res = await ref
          .read(backupRepositoryProvider)
          .importSelectiveBackupZip(
            bytes: bytes,
            physiqueRepo: ref.read(physiqueRepositoryProvider),
            password: password,
            replaceExisting: replace,
          );
      ref.read(workoutDataVersionProvider.notifier).state++;
      ref.read(physiqueDataVersionProvider.notifier).state++;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${res.importedSessions} sessions, ${res.importedPhysiqueEntries} physique entries, ${res.importedPhysiqueMedia} media files.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Restore failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportRawDb() async {
    setState(() => _busy = true);
    try {
      final bytes = await ref
          .read(databaseHelperProvider)
          .exportRawDatabaseBytes();
      final fileName =
          'ppl_tracker_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.db';

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save SQLite Database Backup (.db)',
        fileName: fileName,
        type: FileType.any,
        bytes: bytes,
      );

      final dir = await getApplicationDocumentsDirectory();
      final localCopy = File(p.join(dir.path, fileName));
      await localCopy.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      if (savedPath == null) {
        await Share.shareXFiles([
          XFile(localCopy.path),
        ], text: 'PPL Tracker SQLite Database Backup');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Database backup saved: $savedPath')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Database backup failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _replaceRawDb() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final pf = picked.files.single;
      Uint8List? bytes = pf.bytes;
      if (bytes == null && pf.path != null) {
        bytes = await File(pf.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) return;

      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: const Text('Replace Database?'),
          content: Text(
            'Replace the current local database with "${pf.name}"? A safety copy is kept during validation, and all current workout, nutrition, and body records will be replaced if valid.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryOrange,
              ),
              child: const Text('Replace DB'),
            ),
          ],
        ),
      );
      if (confirm != true) return;

      await ref.read(databaseHelperProvider).replaceDatabaseWithBytes(bytes);
      ref.read(workoutDataVersionProvider.notifier).state++;
      ref.read(planDataVersionProvider.notifier).state++;
      ref.read(nutritionDataVersionProvider.notifier).state++;
      ref.read(bodyDataVersionProvider.notifier).state++;
      ref.read(physiqueDataVersionProvider.notifier).state++;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Database restored successfully! All data reloaded.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Database replace failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
