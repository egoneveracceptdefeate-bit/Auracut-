import 'package:auracut/core/models/look.dart';
import 'package:auracut/core/models/timeline.dart';
import 'package:auracut/features/export/export_plan.dart';
import 'package:flutter_test/flutter_test.dart';

MediaItem vid(String id, int w, int h, {int ms = 10000}) => MediaItem(
      id: id,
      path: '/x/$id.mp4',
      name: '$id.mp4',
      kind: MediaKind.video,
      durationMs: ms,
      width: w,
      height: h,
    );

const song = MediaItem(
  id: 's',
  path: '/x/s.mp3',
  name: 's.mp3',
  kind: MediaKind.audio,
  durationMs: 30000,
);

void main() {
  test('resolution options follow the footage', () {
    final hd = Timeline.empty.addMedia([vid('a', 1920, 1080)]).addToTimeline(vid('a', 1920, 1080), 'c1');
    expect(availableShortSides(hd), [720, 1080]);
    final uhd = Timeline.empty.addMedia([vid('a', 3840, 2160)]).addToTimeline(vid('a', 3840, 2160), 'c1');
    expect(availableShortSides(uhd), [720, 1080, 2160]);
    final small = Timeline.empty.addMedia([vid('a', 640, 360)]).addToTimeline(vid('a', 640, 360), 'c1');
    expect(availableShortSides(small), [720]);
  });

  test('rotation swaps the output shape and crop is respected', () {
    final m = vid('a', 1920, 1080);
    var t = Timeline.empty.addMedia([m]).addToTimeline(m, 'c1');
    expect(outputSize(t, 1080), (width: 1920, height: 1080));
    t = t.setLook('c1', const VideoLook(rotation: 90));
    expect(outputSize(t, 1080), (width: 1080, height: 1920));
    t = t.setLook('c1', const VideoLook(cropL: 0.25, cropR: 0.25)); // 960x1080
    final s = outputSize(t, 720);
    expect(s.width.isEven && s.height.isEven, isTrue);
    expect(s.width < s.height, isTrue);
  });

  test('fps options and bitrate', () {
    expect(availableFps(30), [24, 30]);
    expect(availableFps(59.94), [24, 30, 60]);
    final b1080 = bitrateFor(1920, 1080, 30);
    final b720 = bitrateFor(1280, 720, 30);
    expect(b1080 > b720, isTrue);
    expect(bitrateFor(3840, 2160, 60), lessThanOrEqualTo(60000000));
    expect(estimateBytes(8000000, 10000), greaterThan(9000000));
  });

  test('export job maps clips, speed, look and clamps audio', () {
    final m = vid('a', 1920, 1080);
    var t = Timeline.empty.addMedia([m, song]).addToTimeline(m, 'c1').addToTimeline(song, 'a1');
    t = t.setSpeed('c1', 2.0).setLook('c1', const VideoLook(flipH: true, brightness: 0.3));
    final job = buildExportJob(
      timeline: t,
      settings: const ExportSettings(shortSide: 1080, fps: 30),
      sourceMaxFps: 60,
      texts: const [],
      fileName: 'x.mp4',
    )!;
    expect(job['width'], 1920);
    expect(job['limitFps'], isTrue);
    expect(job['totalMs'], 5000);
    final clip = (job['videoClips'] as List).single as Map;
    expect(clip['speed'], 2.0);
    expect((clip['look'] as Map)['flipH'], isTrue);
    expect(((clip['look'] as Map)['matrix'] as List).length, 20);
    // 30 s of music is cut to the 5 s video.
    final audio = (job['audioClips'] as List).single as Map;
    expect(audio['endMs'], 5000);
    expect(audio['timelineStartMs'], 0);
  });

  test('no video means no job; neutral clips carry no colour matrix', () {
    expect(
      buildExportJob(
        timeline: Timeline.empty,
        settings: const ExportSettings(shortSide: 720, fps: 30),
        sourceMaxFps: 30,
        texts: const [],
        fileName: 'x.mp4',
      ),
      isNull,
    );
    final m = vid('a', 1280, 720);
    final t = Timeline.empty.addMedia([m]).addToTimeline(m, 'c1');
    final job = buildExportJob(
      timeline: t,
      settings: const ExportSettings(shortSide: 720, fps: 30),
      sourceMaxFps: 30,
      texts: const [],
      fileName: 'x.mp4',
    )!;
    expect(job['limitFps'], isFalse);
    expect(((job['videoClips'] as List).single as Map)['look']['matrix'], isNull);
  });
}
