enum PhysiqueMediaType {
  photo('photo', 'Photo'),
  video('video', 'Video');

  const PhysiqueMediaType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static PhysiqueMediaType fromDbValue(String value) {
    return PhysiqueMediaType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => PhysiqueMediaType.photo,
    );
  }
}

enum PhysiquePoseType {
  front('front', 'Front'),
  side('side', 'Side'),
  back('back', 'Back'),
  other('other', 'Other');

  const PhysiquePoseType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static PhysiquePoseType fromDbValue(String value) {
    return PhysiquePoseType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => PhysiquePoseType.other,
    );
  }
}

enum MeasurementUnit {
  cm('cm', 'cm'),
  inch('in', 'in');

  const MeasurementUnit(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static MeasurementUnit fromDbValue(String value) {
    return MeasurementUnit.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => MeasurementUnit.cm,
    );
  }
}

class PhysiqueMedia {
  const PhysiqueMedia({
    this.id,
    required this.entryId,
    required this.mediaType,
    required this.poseType,
    required this.localFilePath,
    this.thumbnailPath,
    this.fileSizeBytes = 0,
    this.durationSeconds,
    required this.createdAt,
  });

  final int? id;
  final int entryId;
  final PhysiqueMediaType mediaType;
  final PhysiquePoseType poseType;
  final String localFilePath; // Relative path inside app documents
  final String? thumbnailPath; // Relative path inside app documents
  final int fileSizeBytes;
  final int? durationSeconds;
  final String createdAt;

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'entry_id': entryId,
    'media_type': mediaType.dbValue,
    'pose_type': poseType.dbValue,
    'local_file_path': localFilePath,
    'thumbnail_path': thumbnailPath,
    'file_size_bytes': fileSizeBytes,
    'duration_seconds': durationSeconds,
    'created_at': createdAt,
  };

  factory PhysiqueMedia.fromMap(Map<String, Object?> map) {
    return PhysiqueMedia(
      id: map['id'] as int?,
      entryId: map['entry_id'] as int,
      mediaType: PhysiqueMediaType.fromDbValue(map['media_type'] as String),
      poseType: PhysiquePoseType.fromDbValue(map['pose_type'] as String),
      localFilePath: map['local_file_path'] as String,
      thumbnailPath: map['thumbnail_path'] as String?,
      fileSizeBytes: map['file_size_bytes'] as int? ?? 0,
      durationSeconds: map['duration_seconds'] as int?,
      createdAt: map['created_at'] as String,
    );
  }
}

class PhysiqueEntry {
  const PhysiqueEntry({
    this.id,
    required this.entryDate,
    required this.weekStartDate,
    this.bodyWeight,
    this.chest,
    this.waist,
    this.leftBiceps,
    this.rightBiceps,
    this.shoulders,
    this.thighs,
    this.calves,
    this.hips,
    this.measurementUnit = MeasurementUnit.cm,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.media = const [],
  });

  final int? id;
  final String entryDate; // YYYY-MM-DD
  final String weekStartDate; // YYYY-MM-DD (Monday)
  final double? bodyWeight; // kg
  final double? chest;
  final double? waist;
  final double? leftBiceps;
  final double? rightBiceps;
  final double? shoulders;
  final double? thighs;
  final double? calves;
  final double? hips;
  final MeasurementUnit measurementUnit;
  final String notes;
  final String createdAt;
  final String updatedAt;
  final List<PhysiqueMedia> media;

  List<PhysiqueMedia> get photos =>
      media.where((m) => m.mediaType == PhysiqueMediaType.photo).toList();

  List<PhysiqueMedia> get videos =>
      media.where((m) => m.mediaType == PhysiqueMediaType.video).toList();

  int get photoCount => photos.length;
  int get videoCount => videos.length;

  PhysiqueMedia? photoForPose(PhysiquePoseType pose) {
    return photos.where((p) => p.poseType == pose).firstOrNull;
  }

  bool get hasAnyMeasurement =>
      chest != null ||
      waist != null ||
      leftBiceps != null ||
      rightBiceps != null ||
      shoulders != null ||
      thighs != null ||
      calves != null ||
      hips != null;

  PhysiqueEntry copyWith({
    int? id,
    String? entryDate,
    String? weekStartDate,
    double? bodyWeight,
    bool clearBodyWeight = false,
    double? chest,
    double? waist,
    double? leftBiceps,
    double? rightBiceps,
    double? shoulders,
    double? thighs,
    double? calves,
    double? hips,
    MeasurementUnit? measurementUnit,
    String? notes,
    String? createdAt,
    String? updatedAt,
    List<PhysiqueMedia>? media,
  }) {
    return PhysiqueEntry(
      id: id ?? this.id,
      entryDate: entryDate ?? this.entryDate,
      weekStartDate: weekStartDate ?? this.weekStartDate,
      bodyWeight: clearBodyWeight ? null : (bodyWeight ?? this.bodyWeight),
      chest: chest ?? this.chest,
      waist: waist ?? this.waist,
      leftBiceps: leftBiceps ?? this.leftBiceps,
      rightBiceps: rightBiceps ?? this.rightBiceps,
      shoulders: shoulders ?? this.shoulders,
      thighs: thighs ?? this.thighs,
      calves: calves ?? this.calves,
      hips: hips ?? this.hips,
      measurementUnit: measurementUnit ?? this.measurementUnit,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      media: media ?? this.media,
    );
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'entry_date': entryDate,
    'week_start_date': weekStartDate,
    'body_weight': bodyWeight,
    'chest': chest,
    'waist': waist,
    'left_biceps': leftBiceps,
    'right_biceps': rightBiceps,
    'shoulders': shoulders,
    'thighs': thighs,
    'calves': calves,
    'hips': hips,
    'measurement_unit': measurementUnit.dbValue,
    'notes': notes,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory PhysiqueEntry.fromMap(
    Map<String, Object?> map, {
    List<PhysiqueMedia> media = const [],
  }) {
    return PhysiqueEntry(
      id: map['id'] as int?,
      entryDate: map['entry_date'] as String,
      weekStartDate: map['week_start_date'] as String,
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
        map['measurement_unit'] as String? ?? 'cm',
      ),
      notes: map['notes'] as String? ?? '',
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
      media: media,
    );
  }
}
