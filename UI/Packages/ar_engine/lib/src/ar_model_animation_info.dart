import 'dart:convert';
import 'dart:typed_data';

import 'package:collection/collection.dart';

import 'ar_model_asset.dart';

const _listEquality = ListEquality<ARModelAnimationClip>();

/// One animation clip declared by a glTF/GLB model.
class ARModelAnimationClip {
  const ARModelAnimationClip({
    required this.index,
    required this.durationSeconds,
    required this.channelCount,
    this.name,
  });

  factory ARModelAnimationClip.fromMap(Map<dynamic, dynamic> map) {
    return ARModelAnimationClip(
      index: _int(map['index']),
      name: _nonBlank(map['name']),
      durationSeconds: _nonNegativeDouble(map['durationSeconds']),
      channelCount: _int(map['channelCount']),
    );
  }

  /// Position in the file's `animations` array. Stable, so it identifies the
  /// clip even when the model leaves it unnamed or reuses a name.
  final int index;

  /// The authoring name, trimmed. Null when the file gives none.
  final String? name;

  /// Length in seconds, taken from the largest keyframe time the file
  /// declares. 0 when the file does not declare keyframe bounds.
  final double durationSeconds;

  /// How many node properties the clip drives.
  final int channelCount;

  Map<String, Object?> toMap() => <String, Object?>{
        'index': index,
        'name': name,
        'durationSeconds': durationSeconds,
        'channelCount': channelCount,
      };

  @override
  bool operator ==(Object other) =>
      other is ARModelAnimationClip &&
      other.index == index &&
      other.name == name &&
      other.durationSeconds == durationSeconds &&
      other.channelCount == channelCount;

  @override
  int get hashCode => Object.hash(index, name, durationSeconds, channelCount);
}

/// What a glTF/GLB model contains that can move. Read from the file header,
/// without decoding any mesh or texture data.
class ARModelAnimationInfo {
  const ARModelAnimationInfo({
    this.clips = const <ARModelAnimationClip>[],
    this.jointCount = 0,
    this.morphTargetCount = 0,
  });

  factory ARModelAnimationInfo.fromMap(Map<dynamic, dynamic> map) {
    final rawClips = map['clips'];
    return ARModelAnimationInfo(
      clips: List<ARModelAnimationClip>.unmodifiable([
        if (rawClips is List)
          for (final raw in rawClips)
            if (raw is Map) ARModelAnimationClip.fromMap(raw),
      ]),
      jointCount: _int(map['jointCount']),
      morphTargetCount: _int(map['morphTargetCount']),
    );
  }

  /// A model with nothing that moves.
  static const none = ARModelAnimationInfo();

  final List<ARModelAnimationClip> clips;

  /// Joints across all skins. A skinned model needs skeletal playback.
  final int jointCount;

  /// Largest number of morph targets on any mesh primitive.
  final int morphTargetCount;

  bool get hasClips => clips.isNotEmpty;

  /// True when a renderer must do skinning to play the clips correctly.
  bool get isSkinned => jointCount > 0;

  /// The longest clip, in seconds. 0 when there are no clips.
  double get longestClipSeconds => clips.fold<double>(
        0,
        (longest, clip) =>
            clip.durationSeconds > longest ? clip.durationSeconds : longest,
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'clips': [for (final clip in clips) clip.toMap()],
        'jointCount': jointCount,
        'morphTargetCount': morphTargetCount,
      };

  @override
  bool operator ==(Object other) =>
      other is ARModelAnimationInfo &&
      _listEquality.equals(clips, other.clips) &&
      other.jointCount == jointCount &&
      other.morphTargetCount == morphTargetCount;

  @override
  int get hashCode =>
      Object.hash(_listEquality.hash(clips), jointCount, morphTargetCount);
}

/// Reads [ARModelAnimationInfo] from the JSON chunk of a binary glTF (GLB 2.0)
/// file. Pure Dart: no plugin, no mesh decoding.
class GlbAnimationReader {
  const GlbAnimationReader._();

  static const _magic = 0x46546C67; // "glTF", little endian
  static const _jsonChunk = 0x4E4F534A; // "JSON"
  static const _headerBytes = 12;
  static const _chunkHeaderBytes = 8;

  /// Largest JSON chunk accepted. Real models keep this in the kilobytes; the
  /// bound stops a hostile file from making the app decode a huge string.
  static const maxJsonBytes = 8 * 1024 * 1024;

  /// Reads the animation info from [bytes], or returns null when [bytes] is
  /// not a readable GLB 2.0 file (wrong magic or version, truncated, bad
  /// JSON, oversized JSON chunk). A valid model without animation returns
  /// [ARModelAnimationInfo.none], so callers can tell the two apart.
  ///
  /// Only the start of the file is needed: pass at least the header and the
  /// first chunk.
  static ARModelAnimationInfo? tryRead(List<int> bytes) {
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    if (data.length < _headerBytes + _chunkHeaderBytes) {
      return null;
    }
    final view = ByteData.sublistView(data);
    if (view.getUint32(0, Endian.little) != _magic ||
        view.getUint32(4, Endian.little) != 2) {
      return null;
    }
    final chunkLength = view.getUint32(_headerBytes, Endian.little);
    final chunkType = view.getUint32(_headerBytes + 4, Endian.little);
    if (chunkType != _jsonChunk || chunkLength > maxJsonBytes) {
      return null;
    }
    final start = _headerBytes + _chunkHeaderBytes;
    final end = start + chunkLength;
    if (end > data.length) {
      return null;
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(data.sublist(start, end)));
    } on FormatException {
      return null;
    }
    if (decoded is! Map) {
      return null;
    }
    return _fromJson(decoded);
  }

  static ARModelAnimationInfo _fromJson(Map<dynamic, dynamic> json) {
    final accessors = _list(json['accessors']);
    final clips = <ARModelAnimationClip>[];
    final animations = _list(json['animations']);
    for (var index = 0; index < animations.length; index++) {
      final animation = animations[index];
      if (animation is! Map) {
        continue;
      }
      final samplers = _list(animation['samplers']);
      var duration = 0.0;
      for (final sampler in samplers) {
        if (sampler is! Map) {
          continue;
        }
        final input = sampler['input'];
        if (input is! int || input < 0 || input >= accessors.length) {
          continue;
        }
        final accessor = accessors[input];
        final max = accessor is Map ? _list(accessor['max']) : const <Object?>[];
        final end = max.isNotEmpty ? max.first : null;
        if (end is num && end.isFinite && end > duration) {
          duration = end.toDouble();
        }
      }
      clips.add(
        ARModelAnimationClip(
          index: index,
          name: _nonBlank(animation['name']),
          durationSeconds: duration,
          channelCount: _list(animation['channels']).length,
        ),
      );
    }

    var joints = 0;
    for (final skin in _list(json['skins'])) {
      if (skin is Map) {
        joints += _list(skin['joints']).length;
      }
    }

    var morphTargets = 0;
    for (final mesh in _list(json['meshes'])) {
      if (mesh is! Map) {
        continue;
      }
      for (final primitive in _list(mesh['primitives'])) {
        if (primitive is Map) {
          final count = _list(primitive['targets']).length;
          if (count > morphTargets) {
            morphTargets = count;
          }
        }
      }
    }

    return ARModelAnimationInfo(
      clips: List<ARModelAnimationClip>.unmodifiable(clips),
      jointCount: joints,
      morphTargetCount: morphTargets,
    );
  }
}

/// Where the animation info lives in [ARModelAsset.metadata].
const arModelAnimationMetadataKey = 'animations';

extension ARModelAssetAnimation on ARModelAsset {
  /// A copy of this asset that carries [info] in its metadata, so it survives
  /// `toMap`/`fromMap`. Other metadata is kept.
  ARModelAsset withAnimationInfo(ARModelAnimationInfo info) {
    return ARModelAsset(
      path: path,
      format: format,
      source: source,
      package: package,
      fallbackSizeMeters: fallbackSizeMeters,
      centerOrigin: centerOrigin,
      metadata: Map<String, Object?>.unmodifiable(<String, Object?>{
        ...metadata,
        arModelAnimationMetadataKey: info.toMap(),
      }),
    );
  }

  /// The animation info stored by [withAnimationInfo]. Null when none was
  /// recorded (which means "not inspected", not "no animation").
  ARModelAnimationInfo? get animationInfo {
    final raw = metadata[arModelAnimationMetadataKey];
    return raw is Map ? ARModelAnimationInfo.fromMap(raw) : null;
  }
}

List<Object?> _list(Object? value) => value is List ? value : const <Object?>[];

int _int(Object? value) => value is num && value.isFinite ? value.toInt() : 0;

double _nonNegativeDouble(Object? value) =>
    value is num && value.isFinite && value > 0 ? value.toDouble() : 0;

String? _nonBlank(Object? value) {
  if (value is! String) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
