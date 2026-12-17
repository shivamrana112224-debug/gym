import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../models/enums.dart';
import '../models/physique_models.dart';
import 'physique_repository.dart';
import 'workout_repository.dart';

class BackupPreview {
  const BackupPreview({
    required this.sessionCount,
    required this.setCount,
    required this.dropSetCount,
    required this.exportedAt,
  });

  final int sessionCount;
  final int setCount;
  final int dropSetCount;
  final String exportedAt;
}

class ImportResult {
  const ImportResult({
    required this.importedSessions,
    required this.skippedDuplicates,
  });

  final int importedSessions;
  final int skippedDuplicates;
}

class BackupOptions {
  const BackupOptions({
    this.includeWorkoutHistory = true,
    this.includeBodyMeasurements = true,
    this.includePhysiquePhotos = false,
    this.includePhysiqueVideos = false,
    this.password,
  });

  final bool includeWorkoutHistory;
  final bool includeBodyMeasurements;
  final bool includePhysiquePhotos;
  final bool includePhysiqueVideos;
  final String? password;

  bool get includesSensitiveMedia =>
      includePhysiquePhotos || includePhysiqueVideos;
}

class SelectiveImportResult {
  const SelectiveImportResult({
    required this.importedSessions,
    required this.skippedSessionDuplicates,
    required this.importedPhysiqueEntries,
    required this.importedPhysiqueMedia,
  });

  final int importedSessions;
  final int skippedSessionDuplicates;
  final int importedPhysiqueEntries;
  final int importedPhysiqueMedia;
}

class CompleteBackupInfo {
  const CompleteBackupInfo({
    required this.format,
    required this.isValid,
    required this.fileSizeBytes,
    this.errorMessage,
    this.createdAt,
    this.appVersion,
    this.schemaVersion,
    this.photoCount = 0,
    this.videoCount = 0,
    this.hasMedia = false,
    this.isEncrypted = false,
  });

  final String format; // 'pplbackup' | 'db' | 'json' | 'zip' | 'unknown'
  final bool isValid;
  final int fileSizeBytes;
  final String? errorMessage;
  final String? createdAt;
  final String? appVersion;
  final int? schemaVersion;
  final int photoCount;
  final int videoCount;
  final bool hasMedia;
  final bool isEncrypted;
}

class CompleteRestoreResult {
  const CompleteRestoreResult({
    required this.format,
    required this.restoredPhotos,
    required this.restoredVideos,
    this.message = 'Backup restored successfully.',
  });

  final String format;
  final int restoredPhotos;
  final int restoredVideos;
  final String message;
}

class BackupRepository {
  BackupRepository(this._dbHelper, this._workoutRepo);

  final DatabaseHelper _dbHelper;
  final WorkoutRepository _workoutRepo;

  Future<String> exportToJson() async {
    final db = await _dbHelper.database;
    final sessions = await _workoutRepo.getAllSessions();
    final settingsRows = await db.query('app_settings');

    final payload = {
      'app': 'ppl_tracker',
      'schemaVersion': DatabaseHelper.currentVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': settingsRows,
      'sessions': sessions.map((s) {
        return {
          'template_id': s.templateId,
          'workout_date': s.workoutDate,
          'status': s.status.dbValue,
          'started_at': s.startedAt,
          'completed_at': s.completedAt,
          'notes': s.notes,
          'created_at': s.createdAt,
          'updated_at': s.updatedAt,
          'exercises': s.exercises.map((se) {
            return {
              'exercise_id': se.exerciseId,
              'sort_order': se.sortOrder,
              'prescribed_sets': se.prescribedSets,
              'rep_range_min': se.repRangeMin,
              'rep_range_max': se.repRangeMax,
              'rest_reference': se.restReference,
              'weight_type': se.weightType.dbValue,
              'created_at': se.createdAt,
              'updated_at': se.updatedAt,
              'sets': se.sets.map((st) {
                return {
                  'set_number': st.setNumber,
                  'weight': st.weight,
                  'reps': st.reps,
                  'is_completed': st.isCompleted ? 1 : 0,
                  'created_at': st.createdAt,
                  'updated_at': st.updatedAt,
                };
              }).toList(),
              'drop_sets': se.dropSets.map((ds) {
                return {
                  'stage_number': ds.stageNumber,
                  'weight': ds.weight,
                  'reps': ds.reps,
                  'is_completed': ds.isCompleted ? 1 : 0,
                  'created_at': ds.createdAt,
                  'updated_at': ds.updatedAt,
                };
              }).toList(),
            };
          }).toList(),
        };
      }).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<String> exportToCsv() async {
    final sessions = await _workoutRepo.getAllSessions();
    final buf = StringBuffer();
    buf.writeln(
      'date,workout_name,status,exercise,set_type,set_or_stage_number,weight_kg,weight_type,reps,completed',
    );

    for (final s in sessions) {
      final workoutName = _csvEscape(s.template?.name ?? 'Workout');
      for (final se in s.exercises) {
        final exName = _csvEscape(se.exercise?.name ?? 'Exercise');
        final wt = _csvEscape(se.weightType.label);
        for (final st in se.sets) {
          buf.writeln(
            '${s.workoutDate},$workoutName,${s.status.dbValue},$exName,working,${st.setNumber},${st.weight ?? ''},$wt,${st.reps ?? ''},${st.isCompleted}',
          );
        }
        for (final ds in se.dropSets) {
          buf.writeln(
            '${s.workoutDate},$workoutName,${s.status.dbValue},$exName,drop_set,${ds.stageNumber},${ds.weight ?? ''},$wt,${ds.reps ?? ''},${ds.isCompleted}',
          );
        }
      }
    }
    return buf.toString();
  }

  BackupPreview validateBackupJson(String rawJson) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      throw const FormatException('Invalid JSON file.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }
    if (decoded['app'] != 'ppl_tracker') {
      throw const FormatException(
        'Unrecognized backup format (missing app=ppl_tracker).',
      );
    }
    final sessions = decoded['sessions'];
    if (sessions is! List) {
      throw const FormatException('Backup is missing the sessions list.');
    }

    int setCount = 0;
    int dropSetCount = 0;

    for (final item in sessions) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid session entry.');
      }
      final templateId = item['template_id'];
      final workoutDate = item['workout_date'];
      final exercises = item['exercises'];
      if (templateId is! int || templateId < 1 || templateId > 7) {
        throw const FormatException('Invalid template_id in backup.');
      }
      if (workoutDate is! String || workoutDate.length != 10) {
        throw const FormatException('Invalid workout_date in backup.');
      }
      if (exercises is! List) {
        throw const FormatException('Session is missing exercises list.');
      }
      for (final ex in exercises) {
        if (ex is! Map<String, dynamic>) {
          throw const FormatException('Invalid session exercise entry.');
        }
        final exId = ex['exercise_id'];
        if (exId is! int || exId < 1 || exId > 30) {
          throw const FormatException('Invalid exercise_id in backup.');
        }
        final sets = ex['sets'];
        if (sets is List) setCount += sets.length;
        final drops = ex['drop_sets'];
        if (drops is List) dropSetCount += drops.length;
      }
    }

    return BackupPreview(
      sessionCount: sessions.length,
      setCount: setCount,
      dropSetCount: dropSetCount,
      exportedAt: decoded['exportedAt'] as String? ?? 'Unknown',
    );
  }

  Future<ImportResult> importFromJson(
    String rawJson, {
    required bool replaceExisting,
  }) async {
    validateBackupJson(rawJson);
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final sessions = decoded['sessions'] as List<dynamic>;

    final db = await _dbHelper.database;
    int imported = 0;
    int skipped = 0;

    await db.transaction((txn) async {
      if (replaceExisting) {
        await txn.delete('workout_sessions');
      }

      for (final item in sessions) {
        final sMap = item as Map<String, dynamic>;
        final templateId = sMap['template_id'] as int;
        final workoutDate = sMap['workout_date'] as String;

        if (!replaceExisting) {
          final existing = await txn.query(
            'workout_sessions',
            columns: ['id'],
            where: 'template_id = ? AND workout_date = ?',
            whereArgs: [templateId, workoutDate],
            limit: 1,
          );
          if (existing.isNotEmpty) {
            skipped++;
            continue;
          }
        }

        final now = DateTime.now().toIso8601String();
        final sessionId = await txn.insert('workout_sessions', {
          'template_id': templateId,
          'workout_date': workoutDate,
          'status':
              (sMap['status'] as String?) ?? SessionStatus.completed.dbValue,
          'started_at': (sMap['started_at'] as String?) ?? now,
          'completed_at': sMap['completed_at'] as String?,
          'notes': (sMap['notes'] as String?) ?? '',
          'created_at': (sMap['created_at'] as String?) ?? now,
          'updated_at': (sMap['updated_at'] as String?) ?? now,
        });

        final exercises = sMap['exercises'] as List<dynamic>;
        for (final exRaw in exercises) {
          final exMap = exRaw as Map<String, dynamic>;
          final seId = await txn.insert('session_exercises', {
            'session_id': sessionId,
            'exercise_id': exMap['exercise_id'] as int,
            'sort_order': exMap['sort_order'] as int,
            'prescribed_sets': exMap['prescribed_sets'] as int,
            'rep_range_min': exMap['rep_range_min'] as int,
            'rep_range_max': exMap['rep_range_max'] as int,
            'rest_reference': (exMap['rest_reference'] as String?) ?? '',
            'weight_type':
                (exMap['weight_type'] as String?) ??
                WeightMeasurementType.machineWeight.dbValue,
            'created_at': (exMap['created_at'] as String?) ?? now,
            'updated_at': (exMap['updated_at'] as String?) ?? now,
          });

          final sets = (exMap['sets'] as List<dynamic>?) ?? const [];
          for (final stRaw in sets) {
            final stMap = stRaw as Map<String, dynamic>;
            await txn.insert('workout_sets', {
              'session_exercise_id': seId,
              'set_number': stMap['set_number'] as int,
              'weight': (stMap['weight'] as num?)?.toDouble(),
              'reps': stMap['reps'] as int?,
              'is_completed': (stMap['is_completed'] as int?) ?? 0,
              'created_at': (stMap['created_at'] as String?) ?? now,
              'updated_at': (stMap['updated_at'] as String?) ?? now,
            });
          }

          final drops = (exMap['drop_sets'] as List<dynamic>?) ?? const [];
          for (final dsRaw in drops) {
            final dsMap = dsRaw as Map<String, dynamic>;
            await txn.insert('drop_sets', {
              'session_exercise_id': seId,
              'stage_number': dsMap['stage_number'] as int,
              'weight': (dsMap['weight'] as num?)?.toDouble(),
              'reps': dsMap['reps'] as int?,
              'is_completed': (dsMap['is_completed'] as int?) ?? 0,
              'created_at': (dsMap['created_at'] as String?) ?? now,
              'updated_at': (dsMap['updated_at'] as String?) ?? now,
            });
          }
        }
        imported++;
      }

      if (replaceExisting && decoded['settings'] is List) {
        for (final row in decoded['settings'] as List<dynamic>) {
          if (row is Map<String, dynamic> &&
              row['key'] is String &&
              row['value'] is String) {
            await txn.insert('app_settings', {
              'key': row['key'] as String,
              'value': row['value'] as String,
              'updated_at': DateTime.now().toIso8601String(),
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
    });

    return ImportResult(importedSessions: imported, skippedDuplicates: skipped);
  }

  static String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  /// Exports a selective offline ZIP (optionally password-encrypted) containing
  /// workout history, body measurements, and/or physique photos & videos.
  Future<Uint8List> exportSelectiveBackupZip({
    required BackupOptions options,
    PhysiqueRepository? physiqueRepo,
  }) async {
    final archive = Archive();
    final manifest = <String, dynamic>{
      'app': 'ppl_tracker',
      'schemaVersion': DatabaseHelper.currentVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'options': {
        'includeWorkoutHistory': options.includeWorkoutHistory,
        'includeBodyMeasurements': options.includeBodyMeasurements,
        'includePhysiquePhotos': options.includePhysiquePhotos,
        'includePhysiqueVideos': options.includePhysiqueVideos,
      },
    };

    if (options.includeWorkoutHistory) {
      final workoutJson = await exportToJson();
      final bytes = utf8.encode(workoutJson);
      archive.addFile(ArchiveFile('workout_data.json', bytes.length, bytes));
    }

    if (physiqueRepo != null &&
        (options.includeBodyMeasurements ||
            options.includePhysiquePhotos ||
            options.includePhysiqueVideos)) {
      final entries = await physiqueRepo.getAllEntries();
      final serializedEntries = <Map<String, dynamic>>[];

      for (final entry in entries) {
        final mediaList = <Map<String, dynamic>>[];
        for (final media in entry.media) {
          final includeThisMedia =
              (media.mediaType == PhysiqueMediaType.photo &&
                  options.includePhysiquePhotos) ||
              (media.mediaType == PhysiqueMediaType.video &&
                  options.includePhysiqueVideos);
          if (!includeThisMedia) continue;

          final file = await physiqueRepo.resolveRelativeFile(
            media.localFilePath,
          );
          if (await file.exists()) {
            final fileBytes = await file.readAsBytes();
            final normPath = media.localFilePath.replaceAll('\\', '/');
            final archivePath = 'media/$normPath';
            archive.addFile(
              ArchiveFile(archivePath, fileBytes.length, fileBytes),
            );

            String? normThumb;
            if (media.thumbnailPath != null &&
                media.thumbnailPath!.isNotEmpty) {
              final thumbFile = await physiqueRepo.resolveRelativeFile(
                media.thumbnailPath!,
              );
              if (await thumbFile.exists()) {
                final thumbBytes = await thumbFile.readAsBytes();
                normThumb = media.thumbnailPath!.replaceAll('\\', '/');
                archive.addFile(
                  ArchiveFile(
                    'media/$normThumb',
                    thumbBytes.length,
                    thumbBytes,
                  ),
                );
              }
            }

            mediaList.add({
              'media_type': media.mediaType.dbValue,
              'pose_type': media.poseType.dbValue,
              'local_file_path': normPath,
              'thumbnail_path': normThumb ?? media.thumbnailPath,
              'file_size_bytes': media.fileSizeBytes,
              'duration_seconds': media.durationSeconds,
              'created_at': media.createdAt,
            });
          }
        }

        final hasMeasurements =
            entry.bodyWeight != null ||
            entry.chest != null ||
            entry.waist != null ||
            entry.leftBiceps != null ||
            entry.rightBiceps != null ||
            entry.shoulders != null ||
            entry.thighs != null ||
            entry.calves != null ||
            entry.hips != null ||
            entry.notes.isNotEmpty;

        if ((options.includeBodyMeasurements && hasMeasurements) ||
            mediaList.isNotEmpty) {
          serializedEntries.add({
            'entry_date': entry.entryDate,
            'week_start_date': entry.weekStartDate,
            if (options.includeBodyMeasurements) ...{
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
            } else ...{
              'measurement_unit': entry.measurementUnit.dbValue,
              'notes': '',
            },
            'created_at': entry.createdAt,
            'updated_at': entry.updatedAt,
            'media': mediaList,
          });
        }
      }

      final physiqueBytes = utf8.encode(
        const JsonEncoder.withIndent(
          '  ',
        ).convert({'entries': serializedEntries}),
      );
      archive.addFile(
        ArchiveFile('physique_data.json', physiqueBytes.length, physiqueBytes),
      );
    }

    final manifestBytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );

    final encodedZip = ZipEncoder().encode(archive);
    final zipBytes = Uint8List.fromList(encodedZip ?? const []);

    final password = options.password?.trim();
    if (password != null && password.isNotEmpty) {
      return _encryptBytes(zipBytes, password);
    }
    return zipBytes;
  }

  /// Imports a selective offline ZIP (encrypted or plain).
  Future<SelectiveImportResult> importSelectiveBackupZip({
    required Uint8List bytes,
    required PhysiqueRepository physiqueRepo,
    String? password,
    bool replaceExisting = false,
  }) async {
    Uint8List zipBytes = bytes;
    if (_isEncryptedBackup(bytes)) {
      if (password == null || password.trim().isEmpty) {
        throw const FormatException(
          'This backup is password-protected. Please enter the password.',
        );
      }
      zipBytes = _decryptBytes(bytes, password.trim());
    }

    final archive = ZipDecoder().decodeBytes(zipBytes);
    ArchiveFile? workoutFile;
    ArchiveFile? physiqueFile;
    final mediaFiles = <String, Uint8List>{};

    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name == 'workout_data.json') {
        workoutFile = file;
      } else if (file.name == 'physique_data.json') {
        physiqueFile = file;
      } else if (file.name.startsWith('media/')) {
        mediaFiles[file.name.substring('media/'.length)] = Uint8List.fromList(
          file.content as List<int>,
        );
      }
    }

    var importedSessions = 0;
    var skippedSessions = 0;
    if (workoutFile != null) {
      final jsonStr = utf8.decode(workoutFile.content as List<int>);
      final res = await importFromJson(
        jsonStr,
        replaceExisting: replaceExisting,
      );
      importedSessions = res.importedSessions;
      skippedSessions = res.skippedDuplicates;
    }

    var importedEntries = 0;
    var importedMedia = 0;
    if (physiqueFile != null) {
      if (replaceExisting) {
        await physiqueRepo.deleteAllPhysiqueData();
      }
      final decoded =
          jsonDecode(utf8.decode(physiqueFile.content as List<int>))
              as Map<String, dynamic>;
      final entries = (decoded['entries'] as List<dynamic>?) ?? const [];

      for (final raw in entries) {
        final map = raw as Map<String, dynamic>;
        final entryDate = map['entry_date'] as String;
        final weekStart = map['week_start_date'] as String;
        final saved = await physiqueRepo.saveEntry(
          PhysiqueEntry(
            entryDate: entryDate,
            weekStartDate: weekStart,
            bodyWeight: (map['body_weight'] as num?)?.toDouble(),
            chest: (map['chest'] as num?)?.toDouble(),
            waist: (map['waist'] as num?)?.toDouble(),
            leftBiceps: (map['left_biceps'] as num?)?.toDouble(),
            rightBiceps: (map['right_biceps'] as num?)?.toDouble(),
            shoulders: (map['shoulders'] as num?)?.toDouble(),
            thighs: (map['thighs'] as num?)?.toDouble(),
            calves: (map['calves'] as num?)?.toDouble(),
            hips: (map['hips'] as num?)?.toDouble(),
            measurementUnit: MeasurementUnit.fromDbValue(
              (map['measurement_unit'] as String?) ?? 'cm',
            ),
            notes: (map['notes'] as String?) ?? '',
            createdAt:
                (map['created_at'] as String?) ??
                DateTime.now().toIso8601String(),
            updatedAt:
                (map['updated_at'] as String?) ??
                DateTime.now().toIso8601String(),
          ),
        );
        importedEntries++;

        final mediaList = (map['media'] as List<dynamic>?) ?? const [];
        for (final mRaw in mediaList) {
          final mMap = mRaw as Map<String, dynamic>;
          final relPath = (mMap['local_file_path'] as String?)?.replaceAll(
            '\\',
            '/',
          );
          if (relPath == null || !mediaFiles.containsKey(relPath)) continue;

          final destFile = await physiqueRepo.resolveRelativeFile(relPath);
          await destFile.parent.create(recursive: true);
          await destFile.writeAsBytes(mediaFiles[relPath]!, flush: true);

          final thumbRel = (mMap['thumbnail_path'] as String?)?.replaceAll(
            '\\',
            '/',
          );
          if (thumbRel != null && mediaFiles.containsKey(thumbRel)) {
            final thumbFile = await physiqueRepo.resolveRelativeFile(thumbRel);
            await thumbFile.parent.create(recursive: true);
            await thumbFile.writeAsBytes(mediaFiles[thumbRel]!, flush: true);
          }

          final db = await _dbHelper.database;
          await db.insert('physique_media', {
            'entry_id': saved.id!,
            'media_type': mMap['media_type'] as String,
            'pose_type': mMap['pose_type'] as String,
            'local_file_path': relPath,
            'thumbnail_path': thumbRel,
            'file_size_bytes': (mMap['file_size_bytes'] as int?) ?? 0,
            'duration_seconds': mMap['duration_seconds'] as int?,
            'created_at':
                (mMap['created_at'] as String?) ??
                DateTime.now().toIso8601String(),
          });
          importedMedia++;
        }
      }
    }

    return SelectiveImportResult(
      importedSessions: importedSessions,
      skippedSessionDuplicates: skippedSessions,
      importedPhysiqueEntries: importedEntries,
      importedPhysiqueMedia: importedMedia,
    );
  }

  static const _encMagic = [
    0x50,
    0x50,
    0x4C,
    0x45,
    0x4E,
    0x43,
    0x31,
  ]; // PPLENC1

  static bool isEncryptedBackupBytes(Uint8List bytes) =>
      _isEncryptedBackup(bytes);

  static bool _isEncryptedBackup(Uint8List bytes) {
    if (bytes.length < _encMagic.length + 16 + 32) return false;
    for (var i = 0; i < _encMagic.length; i++) {
      if (bytes[i] != _encMagic[i]) return false;
    }
    return true;
  }

  static Uint8List _deriveKey(String password, List<int> salt) {
    var block = utf8.encode(password) + salt;
    var digest = sha256.convert(block).bytes;
    for (var i = 0; i < 4096; i++) {
      digest = sha256.convert(digest + salt).bytes;
    }
    return Uint8List.fromList(digest);
  }

  static Uint8List _xorStream(Uint8List data, Uint8List key, List<int> salt) {
    final out = Uint8List(data.length);
    var counter = 0;
    var offset = 0;
    while (offset < data.length) {
      final blockInput = <int>[
        ...key,
        ...salt,
        (counter >> 24) & 0xFF,
        (counter >> 16) & 0xFF,
        (counter >> 8) & 0xFF,
        counter & 0xFF,
      ];
      final keystream = sha256.convert(blockInput).bytes;
      final chunk = min(keystream.length, data.length - offset);
      for (var i = 0; i < chunk; i++) {
        out[offset + i] = data[offset + i] ^ keystream[i];
      }
      offset += chunk;
      counter++;
    }
    return out;
  }

  static Uint8List _encryptBytes(Uint8List plain, String password) {
    final rng = Random.secure();
    final salt = List<int>.generate(16, (_) => rng.nextInt(256));
    final key = _deriveKey(password, salt);
    final cipher = _xorStream(plain, key, salt);
    final mac = Hmac(sha256, key).convert([...salt, ...cipher]).bytes;
    return Uint8List.fromList([..._encMagic, ...salt, ...mac, ...cipher]);
  }

  static Uint8List _decryptBytes(Uint8List encrypted, String password) {
    final headerLen = _encMagic.length;
    final salt = encrypted.sublist(headerLen, headerLen + 16);
    final mac = encrypted.sublist(headerLen + 16, headerLen + 16 + 32);
    final cipher = encrypted.sublist(headerLen + 16 + 32);
    final key = _deriveKey(password, salt);
    final expectedMac = Hmac(sha256, key).convert([...salt, ...cipher]).bytes;
    var diff = 0;
    for (var i = 0; i < 32; i++) {
      diff |= mac[i] ^ expectedMac[i];
    }
    if (diff != 0) {
      throw const FormatException(
        'Incorrect backup password or corrupted file.',
      );
    }
    return _xorStream(Uint8List.fromList(cipher), key, salt);
  }

  // ---------------------------------------------------------------------------
  // Complete Offline Backup (.pplbackup) & Safe Atomic Restore
  // ---------------------------------------------------------------------------

  static const int completeBackupFormatVersion = 1;

  bool _isSafeArchivePath(String entryPath) {
    final normalized = entryPath.replaceAll('\\', '/');
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        normalized.contains('..') ||
        normalized.contains(':')) {
      return false;
    }
    return true;
  }

  Future<String> _sha256File(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  /// Creates a single complete `.pplbackup` archive containing:
  /// - `manifest.json` (format version, app version, schema version, checksums)
  /// - `database/ppl_tracker.db` (WAL-checkpointed SQLite snapshot)
  /// - `media/photos/...`, `media/videos/...`, `media/thumbnails/...`
  /// - `settings/preferences.json`
  Future<File> exportCompleteBackup({
    required PhysiqueRepository physiqueRepo,
    required File outputFile,
    String appVersion = '1.0.0+17',
    String? password,
    void Function(String stage, double progress, String detail)? onProgress,
  }) async {
    onProgress?.call('Preparing database...', 0.12, 'Flushing committed data');

    final dbBytes = await _dbHelper.exportRawDatabaseBytes();
    final db = await _dbHelper.database;
    final settingsRows = await db.query('app_settings');
    final settingsMap = <String, String>{
      for (final r in settingsRows)
        r['key'] as String: (r['value'] as String?) ?? '',
    };
    final settingsBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(settingsMap)),
    );

    final tmpStage = await Directory.systemTemp.createTemp('ppl_export_');
    try {
      final dbStageFile = File(p.join(tmpStage.path, 'ppl_tracker.db'));
      await dbStageFile.writeAsBytes(dbBytes, flush: true);

      final settingsStageFile = File(p.join(tmpStage.path, 'preferences.json'));
      await settingsStageFile.writeAsBytes(settingsBytes, flush: true);

      onProgress?.call(
        'Collecting photos and videos...',
        0.35,
        'Scanning local media',
      );

      final baseDir = await physiqueRepo.getBaseDirectory();
      final physiqueDir = Directory(p.join(baseDir.path, 'physique_progress'));
      final mediaEntries = <({File file, String archivePath, int size})>[];
      int photoCount = 0;
      int videoCount = 0;

      if (await physiqueDir.exists()) {
        await for (final entity in physiqueDir.list(recursive: true)) {
          if (entity is! File) continue;
          final relFromPhysique = p
              .relative(entity.path, from: physiqueDir.path)
              .replaceAll('\\', '/');
          if (!_isSafeArchivePath(relFromPhysique)) continue;
          final size = await entity.length();
          if (relFromPhysique.startsWith('photos/')) photoCount++;
          if (relFromPhysique.startsWith('videos/')) videoCount++;
          mediaEntries.add((
            file: entity,
            archivePath: 'media/$relFromPhysique',
            size: size,
          ));
        }
      }

      onProgress?.call(
        'Creating backup archive...',
        0.60,
        'Packaging ${mediaEntries.length} media files',
      );

      final manifestFiles = <Map<String, dynamic>>[
        {
          'path': 'database/ppl_tracker.db',
          'size': dbBytes.length,
          'sha256': sha256.convert(dbBytes).toString(),
        },
        {
          'path': 'settings/preferences.json',
          'size': settingsBytes.length,
          'sha256': sha256.convert(settingsBytes).toString(),
        },
      ];

      for (var i = 0; i < mediaEntries.length; i++) {
        final m = mediaEntries[i];
        final hash = await _sha256File(m.file);
        manifestFiles.add({
          'path': m.archivePath,
          'size': m.size,
          'sha256': hash,
        });
        if (mediaEntries.isNotEmpty) {
          final frac = 0.60 + (0.20 * ((i + 1) / mediaEntries.length));
          onProgress?.call(
            'Creating backup archive...',
            frac,
            'Hashing ${i + 1}/${mediaEntries.length} files',
          );
        }
      }

      final manifest = <String, dynamic>{
        'formatVersion': completeBackupFormatVersion,
        'app': 'ppl_tracker',
        'appVersion': appVersion,
        'schemaVersion': DatabaseHelper.currentVersion,
        'createdAt': DateTime.now().toIso8601String(),
        'encrypted': password != null && password.isNotEmpty,
        'photoCount': photoCount,
        'videoCount': videoCount,
        'files': manifestFiles,
      };
      final manifestBytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest)),
      );

      await outputFile.parent.create(recursive: true);
      final rawZipFile = (password != null && password.isNotEmpty)
          ? File(p.join(tmpStage.path, 'raw.zip'))
          : outputFile;

      final encoder = ZipFileEncoder();
      encoder.create(rawZipFile.path);
      await encoder.addFile(dbStageFile, 'database/ppl_tracker.db');
      await encoder.addFile(settingsStageFile, 'settings/preferences.json');
      for (final m in mediaEntries) {
        await encoder.addFile(m.file, m.archivePath);
      }
      final manifestFile = File(p.join(tmpStage.path, 'manifest.json'));
      await manifestFile.writeAsBytes(manifestBytes, flush: true);
      await encoder.addFile(manifestFile, 'manifest.json');
      encoder.close();

      if (password != null && password.isNotEmpty) {
        final plainZip = await rawZipFile.readAsBytes();
        final encrypted = _encryptBytes(plainZip, password);
        await outputFile.writeAsBytes(encrypted, flush: true);
      }

      onProgress?.call('Verifying backup...', 0.92, 'Validating archive');
      final info = await inspectBackupFile(outputFile, password: password);
      if (!info.isValid) {
        throw FormatException(
          info.errorMessage ?? 'Generated backup failed verification.',
        );
      }
      onProgress?.call('Saving backup file...', 1.0, 'Done');
      return outputFile;
    } finally {
      if (await tmpStage.exists()) {
        await tmpStage.delete(recursive: true);
      }
    }
  }

  /// Inspects a `.pplbackup`, `.db`, `.json`, or `.zip` file before restore.
  Future<CompleteBackupInfo> inspectBackupFile(
    File file, {
    String? password,
  }) async {
    if (!await file.exists()) {
      return const CompleteBackupInfo(
        format: 'unknown',
        isValid: false,
        fileSizeBytes: 0,
        errorMessage: 'Selected file does not exist.',
      );
    }

    final size = await file.length();
    if (size < 16) {
      return CompleteBackupInfo(
        format: 'unknown',
        isValid: false,
        fileSizeBytes: size,
        errorMessage: 'File is empty or corrupted.',
      );
    }

    final ext = p.extension(file.path).toLowerCase();
    final headerBytes = await file
        .openRead(0, min(size, 32))
        .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));

    // Check raw SQLite .db
    if (headerBytes.length >= 15 &&
        String.fromCharCodes(headerBytes.take(15)) == 'SQLite format 3') {
      return CompleteBackupInfo(
        format: 'db',
        isValid: true,
        fileSizeBytes: size,
        hasMedia: false,
      );
    }

    // Check encrypted magic header
    final isEnc =
        headerBytes.length >= _encMagic.length &&
        List.generate(
          _encMagic.length,
          (i) => headerBytes[i] == _encMagic[i],
        ).every((b) => b);

    if (isEnc && (password == null || password.isEmpty)) {
      return CompleteBackupInfo(
        format: ext == '.pplbackup' ? 'pplbackup' : 'zip',
        isValid: true,
        fileSizeBytes: size,
        isEncrypted: true,
      );
    }

    // Check JSON backup
    if (ext == '.json') {
      try {
        final raw = await file.readAsString();
        final preview = validateBackupJson(raw);
        return CompleteBackupInfo(
          format: 'json',
          isValid: true,
          fileSizeBytes: size,
          createdAt: preview.exportedAt,
          hasMedia: false,
        );
      } catch (e) {
        return CompleteBackupInfo(
          format: 'json',
          isValid: false,
          fileSizeBytes: size,
          errorMessage: 'Invalid JSON backup: $e',
        );
      }
    }

    // Inspect ZIP / .pplbackup archive
    try {
      Uint8List zipBytes;
      if (isEnc) {
        final encBytes = await file.readAsBytes();
        zipBytes = _decryptBytes(encBytes, password!);
      } else {
        zipBytes = await file.readAsBytes();
      }
      final archive = ZipDecoder().decodeBytes(zipBytes);
      final manifestEntry = archive.findFile('manifest.json');
      if (manifestEntry == null) {
        return CompleteBackupInfo(
          format: 'unknown',
          isValid: false,
          fileSizeBytes: size,
          errorMessage: 'Backup archive is missing manifest.json.',
        );
      }

      final manifestJson =
          jsonDecode(utf8.decode(manifestEntry.content as List<int>))
              as Map<String, dynamic>;

      if (manifestJson.containsKey('formatVersion') &&
          archive.findFile('database/ppl_tracker.db') != null) {
        final schemaVersion = (manifestJson['schemaVersion'] as num?)?.toInt();
        if (schemaVersion != null &&
            schemaVersion > DatabaseHelper.currentVersion) {
          return CompleteBackupInfo(
            format: 'pplbackup',
            isValid: false,
            fileSizeBytes: size,
            errorMessage:
                'Backup was created by a newer schema (v$schemaVersion). Please update the app first.',
          );
        }
        final photoCount = (manifestJson['photoCount'] as num?)?.toInt() ?? 0;
        final videoCount = (manifestJson['videoCount'] as num?)?.toInt() ?? 0;
        return CompleteBackupInfo(
          format: 'pplbackup',
          isValid: true,
          fileSizeBytes: size,
          createdAt: manifestJson['createdAt'] as String?,
          appVersion: manifestJson['appVersion'] as String?,
          schemaVersion: schemaVersion,
          photoCount: photoCount,
          videoCount: videoCount,
          hasMedia: (photoCount + videoCount) > 0,
          isEncrypted: isEnc,
        );
      }

      // Legacy selective ZIP
      return CompleteBackupInfo(
        format: 'zip',
        isValid: true,
        fileSizeBytes: size,
        createdAt: manifestJson['exportedAt'] as String?,
        schemaVersion: (manifestJson['schemaVersion'] as num?)?.toInt(),
        isEncrypted: isEnc,
      );
    } catch (e) {
      return CompleteBackupInfo(
        format: 'unknown',
        isValid: false,
        fileSizeBytes: size,
        errorMessage: 'Corrupted or unsupported backup file: $e',
      );
    }
  }

  /// Safely restores `.pplbackup`, `.db`, `.json`, or `.zip` with automatic
  /// rollback if any validation or file operation fails.
  Future<CompleteRestoreResult> restoreCompleteBackup({
    required File backupFile,
    required PhysiqueRepository physiqueRepo,
    String? password,
    void Function(String stage, double progress)? onProgress,
  }) async {
    onProgress?.call('Validating backup...', 0.10);
    final info = await inspectBackupFile(backupFile, password: password);
    if (!info.isValid) {
      throw FormatException(info.errorMessage ?? 'Invalid backup file.');
    }

    if (info.format == 'db') {
      onProgress?.call('Validating database...', 0.50);
      final bytes = await backupFile.readAsBytes();
      await _dbHelper.replaceDatabaseWithBytes(bytes);
      onProgress?.call('Completed', 1.0);
      return const CompleteRestoreResult(
        format: 'db',
        restoredPhotos: 0,
        restoredVideos: 0,
        message: 'Database restored successfully.',
      );
    }

    if (info.format == 'json') {
      onProgress?.call('Importing JSON backup...', 0.50);
      final raw = await backupFile.readAsString();
      final res = await importFromJson(raw, replaceExisting: true);
      onProgress?.call('Completed', 1.0);
      return CompleteRestoreResult(
        format: 'json',
        restoredPhotos: 0,
        restoredVideos: 0,
        message: 'Restored ${res.importedSessions} workout sessions.',
      );
    }

    if (info.format == 'zip') {
      onProgress?.call('Restoring ZIP archive...', 0.50);
      final bytes = await backupFile.readAsBytes();
      final res = await importSelectiveBackupZip(
        bytes: bytes,
        physiqueRepo: physiqueRepo,
        password: password,
      );
      onProgress?.call('Completed', 1.0);
      return CompleteRestoreResult(
        format: 'zip',
        restoredPhotos: res.importedPhysiqueMedia,
        restoredVideos: 0,
        message:
            'Restored ${res.importedSessions} sessions and ${res.importedPhysiqueMedia} media files.',
      );
    }

    // Full `.pplbackup` restore with checksum verification & atomic rollback
    final tmpExtract = await Directory.systemTemp.createTemp('ppl_restore_');
    final baseDir = await physiqueRepo.getBaseDirectory();
    final physiqueDir = Directory(p.join(baseDir.path, 'physique_progress'));
    final safetyMediaDir = Directory(
      p.join(baseDir.path, 'physique_progress_safety_bak'),
    );

    try {
      onProgress?.call('Extracting archive...', 0.25);
      final rawBytes = await backupFile.readAsBytes();
      final zipBytes = (info.isEncrypted && password != null)
          ? _decryptBytes(rawBytes, password)
          : rawBytes;
      final archive = ZipDecoder().decodeBytes(zipBytes);

      final manifestEntry = archive.findFile('manifest.json');
      if (manifestEntry == null) {
        throw const FormatException('Missing manifest.json.');
      }
      final manifestJson =
          jsonDecode(utf8.decode(manifestEntry.content as List<int>))
              as Map<String, dynamic>;
      final expectedChecksums = <String, String>{};
      for (final item in (manifestJson['files'] as List<dynamic>? ?? [])) {
        final m = item as Map<String, dynamic>;
        expectedChecksums[m['path'] as String] = m['sha256'] as String;
      }

      onProgress?.call('Verifying checksums...', 0.45);
      for (final entry in archive.files) {
        if (!entry.isFile) continue;
        final name = entry.name.replaceAll('\\', '/');
        if (!_isSafeArchivePath(name)) {
          throw FormatException('Unsafe archive path rejected: $name');
        }
        final data = entry.content as List<int>;
        if (expectedChecksums.containsKey(name)) {
          final actualHash = sha256.convert(data).toString();
          if (actualHash != expectedChecksums[name]) {
            throw FormatException('Checksum mismatch for $name');
          }
        }
        final outFile = File(p.join(tmpExtract.path, name));
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(data, flush: true);
      }

      final extractedDb = File(
        p.join(tmpExtract.path, 'database', 'ppl_tracker.db'),
      );
      if (!await extractedDb.exists()) {
        throw const FormatException('Missing database inside backup archive.');
      }

      onProgress?.call('Restoring database...', 0.65);
      final extractedDbBytes = await extractedDb.readAsBytes();

      // Safety backup of existing physique_progress directory
      if (await safetyMediaDir.exists()) {
        await safetyMediaDir.delete(recursive: true);
      }
      if (await physiqueDir.exists()) {
        await physiqueDir.rename(safetyMediaDir.path);
      }

      int restoredPhotos = 0;
      int restoredVideos = 0;
      try {
        await _dbHelper.replaceDatabaseWithBytes(extractedDbBytes);

        onProgress?.call('Restoring photos and videos...', 0.85);
        final extractedMedia = Directory(p.join(tmpExtract.path, 'media'));
        await physiqueDir.create(recursive: true);
        if (await extractedMedia.exists()) {
          await for (final entity in extractedMedia.list(recursive: true)) {
            if (entity is! File) continue;
            final rel = p.relative(entity.path, from: extractedMedia.path);
            final dest = File(p.join(physiqueDir.path, rel));
            await dest.parent.create(recursive: true);
            await entity.copy(dest.path);
            final norm = rel.replaceAll('\\', '/');
            if (norm.startsWith('photos/')) restoredPhotos++;
            if (norm.startsWith('videos/')) restoredVideos++;
          }
        }

        if (await safetyMediaDir.exists()) {
          await safetyMediaDir.delete(recursive: true);
        }
        onProgress?.call('Completed', 1.0);
        return CompleteRestoreResult(
          format: 'pplbackup',
          restoredPhotos: restoredPhotos,
          restoredVideos: restoredVideos,
          message:
              'Complete backup restored ($restoredPhotos photos, $restoredVideos videos).',
        );
      } catch (e) {
        // Roll back media directory if anything failed after rename
        if (await physiqueDir.exists()) {
          await physiqueDir.delete(recursive: true);
        }
        if (await safetyMediaDir.exists()) {
          await safetyMediaDir.rename(physiqueDir.path);
        }
        rethrow;
      }
    } finally {
      if (await tmpExtract.exists()) {
        await tmpExtract.delete(recursive: true);
      }
    }
  }
}
