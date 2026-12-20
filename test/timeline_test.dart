import 'package:auracut/core/models/timeline.dart';
import 'package:auracut/core/premium.dart';
import 'package:auracut/features/editor/editor_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const video = MediaItem(
  id: 'm1',
  path: '/x/a.mp4',
  name: 'a.mp4',
  kind: MediaKind.video,
  durationMs: 10000,
  width: 1920,
  height: 1080,
);
const audio = MediaItem(
  id: 'm2',
  path: '/x/b.mp3',
  name: 'b.mp3',
  kind: MediaKind.audio,
  durationMs: 8000,
);

Timeline base() =>
    Timeline.empty.addMedia([video, audio]).addToTimeline(video, 'c1');

void main() {
  fadeTests();
  test('adds video clip with full length', () {
    final t = base();
    expect(t.videoClips.single.durationMs, 10000);
    expect(t.totalMs, 10000);
  });

  test('split creates two clips that keep the total length', () {
    final t = base().splitClip('c1', 4000, 'c2');
    expect(t.videoClips.length, 2);
    expect(t.videoClips[0].durationMs, 4000);
    expect(t.videoClips[1].durationMs, 6000);
    expect(t.videoClips[1].sourceStartMs, 4000);
    expect(t.totalMs, 10000);
  });

  test('split too close to an edge is refused', () {
    final t = base();
    expect(identical(t.splitClip('c1', 50, 'c2'), t), isTrue);
    expect(identical(t.splitClip('c1', 9990, 'c2'), t), isTrue);
  });

  test('trim changes source range and duration', () {
    final t = base().trimClip('c1', 1000, 3000);
    expect(t.totalMs, 2000);
    expect(identical(t.trimClip('c1', 0, 99999), t), isTrue);
  });

  test('speed changes timeline duration, split respects speed', () {
    var t = base().setSpeed('c1', 2.0);
    expect(t.totalMs, 5000);
    t = t.splitClip('c1', 1000, 'c2');
    expect(t.videoClips[0].sourceEndMs, 2000);
    expect(t.totalMs, 5000);
    t = base().setSpeed('c1', 0.5);
    expect(t.totalMs, 20000);
  });

  test('reorder and delete', () {
    var t = base().splitClip('c1', 4000, 'c2').moveVideoClip(0, 1);
    expect(t.videoClips.first.id, 'c2');
    t = t.removeClip('c2');
    expect(t.videoClips.single.id, 'c1');
  });

  test('indexAt and startOf', () {
    final t = base().splitClip('c1', 4000, 'c2');
    expect(t.indexAt(0), 0);
    expect(t.indexAt(3999), 0);
    expect(t.indexAt(4000), 1);
    expect(t.indexAt(10000), isNull);
    expect(t.startOf(1), 4000);
  });

  test('audio clip is placed on the audio track and can be split', () {
    var t = base().addToTimeline(audio, 'a1');
    expect(t.audioClips.single.startMs, 0);
    t = t.splitClip('a1', 3000, 'a2');
    expect(t.audioClips.length, 2);
    expect(t.audioClips[1].startMs, 3000);
  });

  test('removing media removes its clips', () {
    final t = base().splitClip('c1', 4000, 'c2').removeMedia('m1');
    expect(t.videoClips, isEmpty);
    expect(t.media.single.id, 'm2');
  });

  test('json round trip', () {
    final t = base().splitClip('c1', 4000, 'c2').setSpeed('c2', 2.0);
    final back = Timeline.fromJson(t.toJson());
    expect(back.videoClips.length, 2);
    expect(back.videoClips[1].speed, 2.0);
    expect(back.media.first.resolutionLabel, '1920x1080');
  });

  group('EditorController', () {
    test('undo and redo', () {
      final e = EditorController(initial: Timeline.empty, onSave: (_) async {});
      e.addMediaAndPlace([video]);
      expect(e.timeline.videoClips.length, 1);
      e.undo();
      expect(e.timeline.videoClips, isEmpty);
      expect(e.canRedo, isTrue);
      e.redo();
      expect(e.timeline.videoClips.length, 1);
      e.dispose();
    });

    test('split uses clip under playhead and selection clears on delete', () {
      final e = EditorController(initial: Timeline.empty, onSave: (_) async {});
      e.addMediaAndPlace([video]);
      expect(e.split(5000), isTrue);
      expect(e.timeline.videoClips.length, 2);
      e.select(e.timeline.videoClips.first.id);
      e.deleteSelected();
      expect(e.selectedId, isNull);
      expect(e.timeline.videoClips.length, 1);
      e.dispose();
    });

    test('autosave fires after changes', () async {
      Timeline? saved;
      final e = EditorController(
        initial: Timeline.empty,
        onSave: (t) async => saved = t,
        saveDelay: const Duration(milliseconds: 10),
      );
      e.addMediaAndPlace([video]);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(saved?.videoClips.length, 1);
      e.dispose();
    });
  });

  test('owner unlock follows debug mode only', () {
    expect(Entitlements.ownerUnlocked, kDebugMode);
    expect(Entitlements.hasSubscription, isFalse);
  });
}

void fadeTests() {
  group('fades', () {
    test('fade gain ramps in and out', () {
      final t = base().setFades('c1', 2000, 1000);
      final c = t.videoClips.single; // 10 s
      expect(c.fadeGainAt(0), 0);
      expect(c.fadeGainAt(1000), closeTo(0.5, 1e-9));
      expect(c.fadeGainAt(5000), 1);
      expect(c.fadeGainAt(9500), closeTo(0.5, 1e-9));
      expect(c.fadeGainAt(10000), 0);
    });

    test('fades never exceed the clip and survive json', () {
      var t = base().setFades('c1', 8000, 8000);
      final c = t.videoClips.single;
      expect(c.fadeInMs + c.fadeOutMs, lessThanOrEqualTo(c.durationMs));
      t = base().setFades('c1', 500, 700);
      final back = Timeline.fromJson(t.toJson()).videoClips.single;
      expect(back.fadeInMs, 500);
      expect(back.fadeOutMs, 700);
      expect(back.hasFades, isTrue);
    });
  });
}
