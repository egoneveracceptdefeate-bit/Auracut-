import 'package:auracut/core/effects/color_matrix.dart';
import 'package:auracut/core/models/look.dart';
import 'package:auracut/core/models/timeline.dart';
import 'package:auracut/features/editor/editor_controller.dart';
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

Timeline base() =>
    Timeline.empty.addMedia([video]).addToTimeline(video, 'c1');

void main() {
  group('colour matrix', () {
    test('neutral look gives the identity matrix', () {
      final m = lookMatrix(VideoLook.none);
      final id = identity5();
      for (var i = 0; i < 25; i++) {
        expect(m[i], closeTo(id[i], 1e-9));
      }
    });

    test('black and white removes colour', () {
      final m = lookMatrix(const VideoLook(filterId: 'bw'));
      // Pure red and pure blue must map to a grey of equal R, G, B.
      double out(int row, List<double> rgb) =>
          m[row * 5] * rgb[0] + m[row * 5 + 1] * rgb[1] + m[row * 5 + 2] * rgb[2] + m[row * 5 + 4];
      for (final rgb in [
        [255.0, 0.0, 0.0],
        [0.0, 0.0, 255.0],
      ]) {
        expect(out(0, rgb), closeTo(out(1, rgb), 1e-6));
        expect(out(1, rgb), closeTo(out(2, rgb), 1e-6));
      }
    });

    test('brightness raises and exposure scales values', () {
      final b = lookMatrix(const VideoLook(brightness: 0.5));
      expect(b[4], greaterThan(0));
      final e = lookMatrix(const VideoLook(exposure: 1));
      expect(e[0], closeTo(2.828, 0.01)); // 2^1.5
    });

    test('five matrix rows of a Flutter filter have 20 values', () {
      expect(toColorFilterValues(lookMatrix(const VideoLook(filterId: 'vintage'))).length, 20);
    });

    test('free and premium filters are marked', () {
      expect(filterById('bw').premium, isFalse);
      expect(filterById('cinematic').premium, isTrue);
      expect(filterById('does-not-exist').id, 'none');
    });
  });

  group('looks and text on the timeline', () {
    test('look survives split and json', () {
      var t = base().setLook('c1', const VideoLook(rotation: 90, flipH: true, filterId: 'warm'));
      t = t.splitClip('c1', 4000, 'c2');
      expect(t.videoClips[1].look.rotation, 90);
      final back = Timeline.fromJson(t.toJson());
      expect(back.videoClips[1].look.flipH, isTrue);
      expect(back.videoClips[0].look.filterId, 'warm');
    });

    test('text add, update, remove and json', () {
      var t = base().upsertText(const TextOverlay(id: 't1', text: 'Hi'));
      expect(t.texts.single.text, 'Hi');
      t = t.upsertText(t.texts.single.copyWith(text: 'Hello', animation: 'pop'));
      expect(t.texts.length, 1);
      expect(Timeline.fromJson(t.toJson()).texts.single.animation, 'pop');
      t = t.removeText('t1');
      expect(t.texts, isEmpty);
    });

    test('editor controller: drafts, commit and undo', () {
      final e = EditorController(initial: base(), onSave: (_) async {});
      final clip = e.timeline.videoClips.single;
      e.setDraftLook(clip.id, const VideoLook(brightness: 0.4));
      expect(e.lookFor(clip).brightness, 0.4);
      expect(e.timeline.videoClips.single.look.brightness, 0);
      e.commitLook(clip.id, const VideoLook(brightness: 0.4));
      expect(e.timeline.videoClips.single.look.brightness, 0.4);
      e.undo();
      expect(e.timeline.videoClips.single.look.brightness, 0);

      e.setDraftText(const TextOverlay(id: 'd', text: 'Draft', startMs: 1000));
      expect(e.textsAt(500), isEmpty);
      expect(e.textsAt(1500).single.text, 'Draft');
      e.commitText(const TextOverlay(id: 'd', text: 'Final', startMs: 1000));
      expect(e.draftText, isNull);
      expect(e.textsAt(1500).single.text, 'Final');
      e.undo();
      expect(e.timeline.texts, isEmpty);
      e.dispose();
    });
  });
}
