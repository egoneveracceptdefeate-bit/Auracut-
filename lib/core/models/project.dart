/// Metadata for one editing project. The full timeline is added in Phase 3/4.
class Project {
  Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.durationMs = 0,
    this.thumbnailPath,
    this.exported = false,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int durationMs;
  final String? thumbnailPath;

  /// A project that has never been exported is a draft.
  final bool exported;

  bool get isDraft => !exported;

  Project copyWith({
    String? name,
    DateTime? updatedAt,
    int? durationMs,
    String? thumbnailPath,
    bool? exported,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      durationMs: durationMs ?? this.durationMs,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      exported: exported ?? this.exported,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'durationMs': durationMs,
        'thumbnailPath': thumbnailPath,
        'exported': exported,
      };

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      thumbnailPath: json['thumbnailPath'] as String?,
      exported: json['exported'] as bool? ?? false,
    );
  }
}
