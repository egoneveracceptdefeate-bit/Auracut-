import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../core/models/timeline.dart';
import '../export/export_bridge.dart';

class ImportResult {
  const ImportResult(this.items, this.errors);
  final List<MediaItem> items;
  final List<String> errors;
}

/// Imports files using Android's system pickers (no storage permission needed)
/// and copies them into the project so they stay available later.
class MediaImporter {
  MediaImporter(this.mediaDir);

  final Directory mediaDir;
  int _counter = 0;

  static const _videoExt = {'mp4', 'm4v', 'mov', 'mkv', 'webm', '3gp', 'avi'};

  /// Opens the system photo picker. Only videos are accepted.
  Future<ImportResult> pickVideos() async {
    final files = await ImagePicker().pickMultipleMedia();
    final items = <MediaItem>[];
    final errors = <String>[];
    for (final f in files) {
      final ext = _ext(f.name.isNotEmpty ? f.name : f.path);
      final isVideo = (f.mimeType?.startsWith('video/') ?? false) ||
          _videoExt.contains(ext);
      if (!isVideo) {
        errors.add('${f.name} is not a video.');
        continue;
      }
      await _ingest(f.path, f.name, MediaKind.video, items, errors);
    }
    return ImportResult(items, errors);
  }

  /// Opens the system file picker for audio files.
  Future<ImportResult> pickAudio() async {
    final picked = await FilePicker.pickFiles(type: FileType.audio);
    final items = <MediaItem>[];
    final errors = <String>[];
    for (final f in picked) {
      final path = f.path;
      if (path == null) {
        errors.add('${f.name} could not be read.');
        continue;
      }
      await _ingest(path, f.name, MediaKind.audio, items, errors);
    }
    return ImportResult(items, errors);
  }

  /// Saves the audio of an imported video as a separate audio file.
  Future<ImportResult> extractAudio(MediaItem video) async {
    final items = <MediaItem>[];
    final errors = <String>[];
    final id = '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';
    final dest = File('${mediaDir.path}/$id.m4a');
    await mediaDir.create(recursive: true);
    final error = await ExportBridge.extractAudio(video.path, dest.path);
    if (error != null) {
      if (await dest.exists()) await dest.delete();
      errors.add(error);
      return ImportResult(items, errors);
    }
    final probe = VideoPlayerController.file(dest);
    try {
      await probe.initialize();
      items.add(MediaItem(
        id: id,
        path: dest.path,
        name: '${video.name} (audio)',
        kind: MediaKind.audio,
        durationMs: probe.value.duration.inMilliseconds,
      ));
    } catch (_) {
      if (await dest.exists()) await dest.delete();
      errors.add('The extracted audio could not be read.');
    } finally {
      await probe.dispose();
    }
    return ImportResult(items, errors);
  }

  Future<void> _ingest(String sourcePath, String name, MediaKind kind,
      List<MediaItem> items, List<String> errors) async {
    final id = '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';
    final ext = _ext(name.isNotEmpty ? name : sourcePath);
    final dest = File('${mediaDir.path}/$id${ext.isEmpty ? '' : '.$ext'}');
    try {
      await mediaDir.create(recursive: true);
      await File(sourcePath).copy(dest.path);
      final probe = VideoPlayerController.file(dest);
      try {
        await probe.initialize();
        final size = probe.value.size;
        items.add(MediaItem(
          id: id,
          path: dest.path,
          name: name,
          kind: kind,
          durationMs: probe.value.duration.inMilliseconds,
          width: kind == MediaKind.video ? size.width.round() : 0,
          height: kind == MediaKind.video ? size.height.round() : 0,
        ));
      } finally {
        await probe.dispose();
      }
    } catch (_) {
      if (await dest.exists()) await dest.delete();
      errors.add('$name could not be imported (unsupported or damaged file).');
    }
  }

  static String _ext(String name) {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }
}
