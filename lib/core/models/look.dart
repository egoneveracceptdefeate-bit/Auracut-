/// Visual settings of one video clip: geometry and colour.
/// The same values drive the preview and (later) the export.
class VideoLook {
  const VideoLook({
    this.rotation = 0,
    this.flipH = false,
    this.flipV = false,
    this.cropL = 0,
    this.cropT = 0,
    this.cropR = 0,
    this.cropB = 0,
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.exposure = 0,
    this.filterId = 'none',
  });

  static const none = VideoLook();

  /// 0, 90, 180 or 270 degrees clockwise.
  final int rotation;
  final bool flipH;
  final bool flipV;

  /// Crop as fractions (0..1) removed from each side of the source frame.
  final double cropL;
  final double cropT;
  final double cropR;
  final double cropB;

  /// Adjustments, each from -1 to 1 (0 = unchanged).
  final double brightness;
  final double contrast;
  final double saturation;
  final double exposure;

  final String filterId;

  bool get hasCrop => cropL > 0 || cropT > 0 || cropR > 0 || cropB > 0;
  bool get hasColor =>
      brightness != 0 ||
      contrast != 0 ||
      saturation != 0 ||
      exposure != 0 ||
      filterId != 'none';

  VideoLook copyWith({
    int? rotation,
    bool? flipH,
    bool? flipV,
    double? cropL,
    double? cropT,
    double? cropR,
    double? cropB,
    double? brightness,
    double? contrast,
    double? saturation,
    double? exposure,
    String? filterId,
  }) =>
      VideoLook(
        rotation: rotation ?? this.rotation,
        flipH: flipH ?? this.flipH,
        flipV: flipV ?? this.flipV,
        cropL: cropL ?? this.cropL,
        cropT: cropT ?? this.cropT,
        cropR: cropR ?? this.cropR,
        cropB: cropB ?? this.cropB,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
        exposure: exposure ?? this.exposure,
        filterId: filterId ?? this.filterId,
      );

  Map<String, dynamic> toJson() => {
        'rotation': rotation,
        'flipH': flipH,
        'flipV': flipV,
        'cropL': cropL,
        'cropT': cropT,
        'cropR': cropR,
        'cropB': cropB,
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'exposure': exposure,
        'filterId': filterId,
      };

  factory VideoLook.fromJson(Map<String, dynamic> j) {
    double d(String k) => (j[k] as num?)?.toDouble() ?? 0;
    return VideoLook(
      rotation: (j['rotation'] as num?)?.toInt() ?? 0,
      flipH: j['flipH'] as bool? ?? false,
      flipV: j['flipV'] as bool? ?? false,
      cropL: d('cropL'),
      cropT: d('cropT'),
      cropR: d('cropR'),
      cropB: d('cropB'),
      brightness: d('brightness'),
      contrast: d('contrast'),
      saturation: d('saturation'),
      exposure: d('exposure'),
      filterId: j['filterId'] as String? ?? 'none',
    );
  }
}

/// A text layer shown over the video for a time range.
class TextOverlay {
  const TextOverlay({
    required this.id,
    this.text = 'Your text',
    this.startMs = 0,
    this.durationMs = 3000,
    this.fontFamily = 'sans-serif',
    this.colorValue = 0xFFFFFFFF,
    this.size = 0.07,
    this.x = 0.5,
    this.y = 0.5,
    this.shadow = true,
    this.outline = false,
    this.background = false,
    this.animation = 'none',
  });

  final String id;
  final String text;
  final int startMs;
  final int durationMs;
  final String fontFamily;
  final int colorValue;

  /// Font height as a fraction of the video frame height.
  final double size;

  /// Centre of the text as a fraction of the frame (0..1).
  final double x;
  final double y;
  final bool shadow;
  final bool outline;
  final bool background;

  /// none, fade, pop, slide, typewriter
  final String animation;

  int get endMs => startMs + durationMs;

  TextOverlay copyWith({
    String? text,
    int? startMs,
    int? durationMs,
    String? fontFamily,
    int? colorValue,
    double? size,
    double? x,
    double? y,
    bool? shadow,
    bool? outline,
    bool? background,
    String? animation,
  }) =>
      TextOverlay(
        id: id,
        text: text ?? this.text,
        startMs: startMs ?? this.startMs,
        durationMs: durationMs ?? this.durationMs,
        fontFamily: fontFamily ?? this.fontFamily,
        colorValue: colorValue ?? this.colorValue,
        size: size ?? this.size,
        x: x ?? this.x,
        y: y ?? this.y,
        shadow: shadow ?? this.shadow,
        outline: outline ?? this.outline,
        background: background ?? this.background,
        animation: animation ?? this.animation,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'startMs': startMs,
        'durationMs': durationMs,
        'fontFamily': fontFamily,
        'colorValue': colorValue,
        'size': size,
        'x': x,
        'y': y,
        'shadow': shadow,
        'outline': outline,
        'background': background,
        'animation': animation,
      };

  factory TextOverlay.fromJson(Map<String, dynamic> j) => TextOverlay(
        id: j['id'] as String,
        text: j['text'] as String? ?? '',
        startMs: (j['startMs'] as num?)?.toInt() ?? 0,
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 3000,
        fontFamily: j['fontFamily'] as String? ?? 'sans-serif',
        colorValue: (j['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
        size: (j['size'] as num?)?.toDouble() ?? 0.07,
        x: (j['x'] as num?)?.toDouble() ?? 0.5,
        y: (j['y'] as num?)?.toDouble() ?? 0.5,
        shadow: j['shadow'] as bool? ?? true,
        outline: j['outline'] as bool? ?? false,
        background: j['background'] as bool? ?? false,
        animation: j['animation'] as String? ?? 'none',
      );
}
