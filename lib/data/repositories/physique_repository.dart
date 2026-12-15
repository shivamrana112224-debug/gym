import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../models/physique_models.dart';
import 'analytics_repository.dart';

class StorageUsageInfo {
  const StorageUsageInfo({
    required this.workoutDbBytes,
    required this.physiquePhotosBytes,
    required this.physiqueVideosBytes,
    required this.physiqueThumbnailsBytes,
    required this.photoCount,
    required this.videoCount,
  });

  final int workoutDbBytes;
  final int physiquePhotosBytes;
  final int physiqueVideosBytes;
  final int physiqueThumbnailsBytes;
  final int photoCount;
  final int videoCount;

  int get totalBytes =>
      workoutDbBytes +
      physiquePhotosBytes +
      physiqueVideosBytes +
      physiqueThumbnailsBytes;

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class PhysiqueRepository {
  PhysiqueRepository(this._dbHelper, {this.customBaseDirPath});

  static String weekStartFor(DateTime date) {
    final monday = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '${monday.year}-$m-$d';
  }

  final DatabaseHelper _dbHelper;
  final String? customBaseDirPath;

  static const MethodChannel _storageChannel = MethodChannel(
    'com.ppltracker/storage',
  );

  Future<Database> get _db => _dbHelper.database;

  Future<Directory> getBaseDirectory() async {
    if (customBaseDirPath != null) {
      final dir = Directory(customBaseDirPath!);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return dir;
    }
    return getApplicationDocumentsDirectory();
  }

  Future<Directory> _ensureSubdir(String relative) async {
    final base = await getBaseDirectory();
    final dir = Directory(p.join(base.path, relative));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          await _storageChannel.invokeMethod<void>('excludeFromBackup', {
            'paths': [dir.path],
          });
        } catch (_) {}
      }
    }
    return dir;
  }

  Future<File> resolveRelativeFile(String relativePath) async {
    final base = await getBaseDirectory();
    return File(p.join(base.path, relativePath));
  }

  Future<List<PhysiqueEntry>> getAllEntries() async {
    final db = await _db;
    final rows = await db.query(
      'physique_entries',
      orderBy: 'entry_date DESC, id DESC',
    );
    final entries = <PhysiqueEntry>[];
    for (final row in rows) {
      entries.add(await _hydrateEntry(db, row));
    }
    return entries;
  }

  Future<PhysiqueEntry?> getEntryById(int id) async {
    final db = await _db;
    final rows = await db.query(
      'physique_entries',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateEntry(db, rows.first);
  }

  Future<PhysiqueEntry> saveEntry(PhysiqueEntry entry) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final entryDt = DateTime.parse(entry.entryDate);
    final weekStart = AnalyticsRepository.formatYmd(
      AnalyticsRepository.startOfWeek(entryDt),
    );

    if (entry.id == null) {
      final id = await db.insert('physique_entries', {
        'entry_date': entry.entryDate,
        'week_start_date': weekStart,
        'body_weight': entry.bodyWeight,
        'chest': entry.chest,
        'waist': entry.waist,
        'left_biceps': entry.leftBiceps,
        'right_biceps': entry.rightBiceps,
        'shoulders': entry.shoulders,
        'thighs': entry.thighs,
        'calves': entry.calves,
        'hips': entry.hips,
        'measurement_unit': entry.measurementUnit.dbValue,
        'notes': entry.notes,
        'created_at': now,
        'updated_at': now,
      });
      return (await getEntryById(id))!;
    } else {
      await db.update(
        'physique_entries',
        {
          'entry_date': entry.entryDate,
          'week_start_date': weekStart,
          'body_weight': entry.bodyWeight,
          'chest': entry.chest,
          'waist': entry.waist,
          'left_biceps': entry.leftBiceps,
          'right_biceps': entry.rightBiceps,
          'shoulders': entry.shoulders,
          'thighs': entry.thighs,
          'calves': entry.calves,
          'hips': entry.hips,
          'measurement_unit': entry.measurementUnit.dbValue,
          'notes': entry.notes,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [entry.id],
      );
      return (await getEntryById(entry.id!))!;
    }
  }

  Future<PhysiqueMedia> addPhoto({
    required int entryId,
    required File sourceFile,
    required PhysiquePoseType poseType,
  }) async {
    final photosDir = await _ensureSubdir(
      p.join('physique_progress', 'photos'),
    );
    final thumbsDir = await _ensureSubdir(
      p.join('physique_progress', 'thumbnails'),
    );

    final ts = DateTime.now().millisecondsSinceEpoch;
    final ext = p.extension(sourceFile.path).isEmpty
        ? '.jpg'
        : p.extension(sourceFile.path);
    final fileName = 'p_${entryId}_${poseType.dbValue}_$ts$ext';
    final destFile = File(p.join(photosDir.path, fileName));
    await sourceFile.copy(destFile.path);

    // Generate optimized thumbnail
    String? thumbRelPath;
    try {
      final bytes = await destFile.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        final resized = decoded.width > 420
            ? img.copyResize(decoded, width: 420)
            : decoded;
        final thumbName = 't_${entryId}_${poseType.dbValue}_$ts.jpg';
        final thumbFile = File(p.join(thumbsDir.path, thumbName));
        await thumbFile.writeAsBytes(img.encodeJpg(resized, quality: 82));
        thumbRelPath = p.join('physique_progress', 'thumbnails', thumbName);
      }
    } catch (_) {
      // Fallback: UI uses original photo if thumbnail generation fails
    }

    final fileSize = await destFile.length();
    final relPath = p.join('physique_progress', 'photos', fileName);
    final now = DateTime.now().toIso8601String();

    final db = await _db;
    final id = await db.insert('physique_media', {
      'entry_id': entryId,
      'media_type': PhysiqueMediaType.photo.dbValue,
      'pose_type': poseType.dbValue,
      'local_file_path': relPath,
      'thumbnail_path': thumbRelPath,
      'file_size_bytes': fileSize,
      'duration_seconds': null,
      'created_at': now,
    });

    return PhysiqueMedia(
      id: id,
      entryId: entryId,
      mediaType: PhysiqueMediaType.photo,
      poseType: poseType,
      localFilePath: relPath,
      thumbnailPath: thumbRelPath,
      fileSizeBytes: fileSize,
      createdAt: now,
    );
  }

  Future<PhysiqueMedia> addVideo({
    required int entryId,
    required File sourceFile,
    required PhysiquePoseType poseType,
    int? durationSeconds,
  }) async {
    final videosDir = await _ensureSubdir(
      p.join('physique_progress', 'videos'),
    );

    final ts = DateTime.now().millisecondsSinceEpoch;
    final ext = p.extension(sourceFile.path).isEmpty
        ? '.mp4'
        : p.extension(sourceFile.path);
    final fileName = 'v_${entryId}_${poseType.dbValue}_$ts$ext';
    final destFile = File(p.join(videosDir.path, fileName));
    await sourceFile.copy(destFile.path);

    final fileSize = await destFile.length();
    final relPath = p.join('physique_progress', 'videos', fileName);
    final now = DateTime.now().toIso8601String();

    final db = await _db;
    final id = await db.insert('physique_media', {
      'entry_id': entryId,
      'media_type': PhysiqueMediaType.video.dbValue,
      'pose_type': poseType.dbValue,
      'local_file_path': relPath,
      'thumbnail_path': null,
      'file_size_bytes': fileSize,
      'duration_seconds': durationSeconds,
      'created_at': now,
    });

    return PhysiqueMedia(
      id: id,
      entryId: entryId,
      mediaType: PhysiqueMediaType.video,
      poseType: poseType,
      localFilePath: relPath,
      fileSizeBytes: fileSize,
      durationSeconds: durationSeconds,
      createdAt: now,
    );
  }

  Future<void> deleteMedia(PhysiqueMedia media) async {
    final db = await _db;
    if (media.id != null) {
      await db.delete('physique_media', where: 'id = ?', whereArgs: [media.id]);
    }
    await _safeDeleteFile(media.localFilePath);
    if (media.thumbnailPath != null) {
      await _safeDeleteFile(media.thumbnailPath!);
    }
  }

  Future<void> deleteEntry(int entryId) async {
    final entry = await getEntryById(entryId);
    if (entry != null) {
      for (final m in entry.media) {
        await _safeDeleteFile(m.localFilePath);
        if (m.thumbnailPath != null) {
          await _safeDeleteFile(m.thumbnailPath!);
        }
      }
    }
    final db = await _db;
    await db.delete('physique_entries', where: 'id = ?', whereArgs: [entryId]);
  }

  Future<void> deleteAllPhysiqueData() async {
    final entries = await getAllEntries();
    for (final e in entries) {
      if (e.id != null) await deleteEntry(e.id!);
    }
    final base = await getBaseDirectory();
    final root = Directory(p.join(base.path, 'physique_progress'));
    if (root.existsSync()) {
      await root.delete(recursive: true);
    }
  }

  Future<StorageUsageInfo> getStorageUsage() async {
    int dbBytes = 0;
    try {
      final supportDir = customBaseDirPath != null
          ? Directory(customBaseDirPath!)
          : await getApplicationSupportDirectory();
      final dbFile = File(p.join(supportDir.path, DatabaseHelper.dbFileName));
      if (dbFile.existsSync()) dbBytes = await dbFile.length();
    } catch (_) {}

    final photosDir = await _ensureSubdir(
      p.join('physique_progress', 'photos'),
    );
    final videosDir = await _ensureSubdir(
      p.join('physique_progress', 'videos'),
    );
    final thumbsDir = await _ensureSubdir(
      p.join('physique_progress', 'thumbnails'),
    );

    final (photoBytes, photoCount) = await _dirStats(photosDir);
    final (videoBytes, videoCount) = await _dirStats(videosDir);
    final (thumbBytes, _) = await _dirStats(thumbsDir);

    return StorageUsageInfo(
      workoutDbBytes: dbBytes,
      physiquePhotosBytes: photoBytes,
      physiqueVideosBytes: videoBytes,
      physiqueThumbnailsBytes: thumbBytes,
      photoCount: photoCount,
      videoCount: videoCount,
    );
  }

  Future<int> cleanupUnusedMediaFiles() async {
    final db = await _db;
    final rows = await db.query(
      'physique_media',
      columns: ['local_file_path', 'thumbnail_path'],
    );
    final referenced = <String>{};
    for (final r in rows) {
      final p1 = r['local_file_path'] as String?;
      final p2 = r['thumbnail_path'] as String?;
      if (p1 != null) referenced.add(p.normalize(p1));
      if (p2 != null) referenced.add(p.normalize(p2));
    }

    int removed = 0;
    final base = await getBaseDirectory();
    for (final sub in ['photos', 'videos', 'thumbnails']) {
      final dir = Directory(p.join(base.path, 'physique_progress', sub));
      if (!dir.existsSync()) continue;
      await for (final entity in dir.list()) {
        if (entity is File) {
          final rel = p.normalize(p.relative(entity.path, from: base.path));
          if (!referenced.contains(rel)) {
            await entity.delete();
            removed++;
          }
        }
      }
    }
    return removed;
  }

  Future<(int, int)> _dirStats(Directory dir) async {
    int bytes = 0;
    int count = 0;
    if (!dir.existsSync()) return (0, 0);
    await for (final entity in dir.list()) {
      if (entity is File) {
        bytes += await entity.length();
        count++;
      }
    }
    return (bytes, count);
  }

  Future<void> _safeDeleteFile(String relativePath) async {
    try {
      final f = await resolveRelativeFile(relativePath);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }

  Future<PhysiqueEntry> _hydrateEntry(
    Database db,
    Map<String, Object?> row,
  ) async {
    final mediaRows = await db.query(
      'physique_media',
      where: 'entry_id = ?',
      whereArgs: [row['id']],
      orderBy: 'created_at ASC, id ASC',
    );
    return PhysiqueEntry.fromMap(
      row,
      media: mediaRows.map(PhysiqueMedia.fromMap).toList(),
    );
  }
}
