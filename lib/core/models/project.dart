import 'timeline.dart';

/// One editing project: metadata plus its timeline.
class Project {
  Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.durationMs = 0,
    this.thumbnailPath,
    this.exported = false,
    this.timeline = Timeline.empty,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int durationMs;
  final String? thumbnailPath;

  /// A project that has never been exported is a draft.
  final bool exported;
  final Timeline timeline;

  bool get isDraft => !exported;

  Project copyWith({
    String? name,
    DateTime? updatedAt,
    int? durationMs,
    String? thumbnailPath,
    bool? exported,
    Timeline? timeline,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      durationMs: durationMs ?? this.durationMs,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      exported: exported ?? this.exported,
      timeline: timeline ?? this.timeline,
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
        'timeline': timeline.toJson(),
      };

  factory Project.fromJson(Map<String, dynamic> json) {
    final tl = json['timeline'];
    return Project(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      thumbnailPath: json['thumbnailPath'] as String?,
      exported: json['exported'] as bool? ?? false,
      timeline: tl is Map<String, dynamic> ? Timeline.fromJson(tl) : Timeline.empty,
    );
  }
}
