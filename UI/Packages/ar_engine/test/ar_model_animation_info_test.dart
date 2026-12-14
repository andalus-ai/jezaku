import 'dart:convert';
import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a minimal GLB 2.0 file: header + JSON chunk (+ optional BIN chunk).
Uint8List _glb(
  Object? json, {
  int version = 2,
  int? magic,
  int? chunkType,
  int? declaredChunkLength,
  bool withBin = true,
}) {
  List<int> payload = utf8.encode(json is String ? json : jsonEncode(json));
  // JSON chunks are padded with spaces to a 4-byte boundary.
  while (payload.length % 4 != 0) {
    payload = [...payload, 0x20];
  }
  final bin = withBin ? <int>[1, 2, 3, 4] : <int>[];
  final total = 12 + 8 + payload.length + (withBin ? 8 + bin.length : 0);
  final out = BytesBuilder();
  final header = ByteData(12)
    ..setUint32(0, magic ?? 0x46546C67, Endian.little)
    ..setUint32(4, version, Endian.little)
    ..setUint32(8, total, Endian.little);
  out.add(header.buffer.asUint8List());
  final chunk = ByteData(8)
    ..setUint32(0, declaredChunkLength ?? payload.length, Endian.little)
    ..setUint32(4, chunkType ?? 0x4E4F534A, Endian.little);
  out.add(chunk.buffer.asUint8List());
  out.add(payload);
  if (withBin) {
    final binChunk = ByteData(8)
      ..setUint32(0, bin.length, Endian.little)
      ..setUint32(4, 0x004E4942, Endian.little);
    out.add(binChunk.buffer.asUint8List());
    out.add(bin);
  }
  return out.toBytes();
}

/// Typed empties for the JSON fixtures (strict inference rejects bare `{}`).
const _o = <String, Object?>{};
const _l = <Object?>[];

const _plain = <String, Object?>{
  'asset': {'version': '2.0'},
  'meshes': [
    {
      'primitives': [<String, Object?>{}],
    },
  ],
};

void main() {
  group('GlbAnimationReader.tryRead', () {
    test('a static model reads as having nothing that moves', () {
      final info = GlbAnimationReader.tryRead(_glb(_plain));

      expect(info, isNotNull);
      expect(info, ARModelAnimationInfo.none);
      expect(info!.hasClips, isFalse);
      expect(info.isSkinned, isFalse);
      expect(info.longestClipSeconds, 0);
    });

    test('reads clip names, durations and channel counts', () {
      final info = GlbAnimationReader.tryRead(
        _glb({
          'accessors': [
            {
              'max': [1.5],
            },
            {
              'max': [4],
            },
            {
              'max': [0.5],
            },
          ],
          'animations': [
            {
              'name': '  Walk ',
              'channels': [_o, _o, _o],
              'samplers': [
                {'input': 0},
                {'input': 2},
              ],
            },
            {
              'name': 'Wave',
              'channels': [_o],
              'samplers': [
                {'input': 1},
              ],
            },
          ],
        }),
      );

      expect(info!.clips, hasLength(2));
      final walk = info.clips[0];
      expect(walk.index, 0);
      expect(walk.name, 'Walk');
      expect(walk.durationSeconds, 1.5, reason: 'longest sampler input wins');
      expect(walk.channelCount, 3);
      expect(info.clips[1].name, 'Wave');
      expect(info.clips[1].durationSeconds, 4);
      expect(info.longestClipSeconds, 4);
      expect(info.hasClips, isTrue);
    });

    test('keeps unnamed clips addressable by index', () {
      final info = GlbAnimationReader.tryRead(
        _glb({
          'animations': [
            {'channels': _l, 'samplers': _l},
            {'name': '   ', 'channels': _l, 'samplers': _l},
          ],
        }),
      );

      expect(info!.clips.map((clip) => clip.name), [null, null]);
      expect(info.clips.map((clip) => clip.index), [0, 1]);
    });

    test('a clip without keyframe bounds has duration 0', () {
      final info = GlbAnimationReader.tryRead(
        _glb({
          'accessors': [
            <String, Object?>{},
            {'max': _l},
            {
              'max': ['soon'],
            },
          ],
          'animations': [
            {
              'channels': [_o],
              'samplers': [
                {'input': 0},
                {'input': 1},
                {'input': 2},
                {'input': 99},
                {'input': -1},
                {'input': 'x'},
                'not a sampler',
              ],
            },
          ],
        }),
      );

      expect(info!.clips.single.durationSeconds, 0);
    });

    test('ignores a negative keyframe bound', () {
      final info = GlbAnimationReader.tryRead(
        _glb({
          'accessors': [
            {
              'max': [-3],
            },
          ],
          'animations': [
            {
              'samplers': [
                {'input': 0},
              ],
            },
          ],
        }),
      );

      expect(info!.clips.single.durationSeconds, 0);
    });

    test('counts joints across skins and the most morph targets', () {
      final info = GlbAnimationReader.tryRead(
        _glb({
          'skins': [
            {
              'joints': [0, 1, 2],
            },
            {
              'joints': [3, 4],
            },
            'broken',
          ],
          'meshes': [
            {
              'primitives': [
                {
                  'targets': [_o, _o],
                },
                {
                  'targets': [_o, _o, _o],
                },
              ],
            },
            {
              'primitives': [
                {
                  'targets': [_o],
                },
              ],
            },
          ],
        }),
      );

      expect(info!.jointCount, 5);
      expect(info.isSkinned, isTrue);
      expect(info.morphTargetCount, 3);
    });

    test('works for a file that is only the header and JSON chunk', () {
      final info = GlbAnimationReader.tryRead(
        _glb(
          {
            'animations': [
              {'name': 'Spin', 'channels': [_o], 'samplers': _l},
            ],
          },
          withBin: false,
        ),
      );

      expect(info!.clips.single.name, 'Spin');
    });

    test('accepts a plain List<int>', () {
      final bytes = _glb(_plain).toList();

      expect(GlbAnimationReader.tryRead(bytes), ARModelAnimationInfo.none);
    });

    group('rejects what it cannot read', () {
      test('empty and too short input', () {
        expect(GlbAnimationReader.tryRead(const <int>[]), isNull);
        expect(GlbAnimationReader.tryRead(Uint8List(19)), isNull);
      });

      test('wrong magic', () {
        expect(GlbAnimationReader.tryRead(_glb(_plain, magic: 0x12345678)),
            isNull);
      });

      test('glTF 1.0', () {
        expect(GlbAnimationReader.tryRead(_glb(_plain, version: 1)), isNull);
      });

      test('first chunk is not JSON', () {
        expect(
          GlbAnimationReader.tryRead(_glb(_plain, chunkType: 0x004E4942)),
          isNull,
        );
      });

      test('chunk longer than the data', () {
        expect(
          GlbAnimationReader.tryRead(
            _glb(_plain, withBin: false, declaredChunkLength: 100000),
          ),
          isNull,
        );
      });

      test('chunk above the size limit', () {
        expect(
          GlbAnimationReader.tryRead(
            _glb(
              _plain,
              declaredChunkLength: GlbAnimationReader.maxJsonBytes + 4,
            ),
          ),
          isNull,
        );
      });

      test('invalid JSON', () {
        expect(GlbAnimationReader.tryRead(_glb('{ not json')), isNull);
      });

      test('invalid UTF-8', () {
        final bytes = _glb(_plain);
        bytes[20] = 0xFF;
        expect(GlbAnimationReader.tryRead(bytes), isNull);
      });

      test('JSON that is not an object', () {
        expect(GlbAnimationReader.tryRead(_glb('[1, 2]')), isNull);
      });

      test('a truncated download', () {
        final bytes = _glb(_plain);
        expect(
          GlbAnimationReader.tryRead(bytes.sublist(0, bytes.length - 20)),
          isNull,
        );
      });
    });
  });

  group('ARModelAssetAnimation', () {
    const info = ARModelAnimationInfo(
      clips: [
        ARModelAnimationClip(
          index: 0,
          name: 'Walk',
          durationSeconds: 1.5,
          channelCount: 3,
        ),
      ],
      jointCount: 24,
      morphTargetCount: 2,
    );

    test('metadata round trip keeps other metadata', () {
      final asset = ARModelAsset.fromPath(
        'assets/models/fox.glb',
        metadata: const <String, Object?>{'category': 'memory_object'},
      ).withAnimationInfo(info);

      expect(asset.metadata['category'], 'memory_object');
      expect(asset.animationInfo, info);
    });

    test('survives toMap and fromMap', () {
      final asset = ARModelAsset.fromPath('assets/models/fox.glb')
          .withAnimationInfo(info);

      final restored = ARModelAsset.fromMap(asset.toMap());

      expect(restored.animationInfo, info);
      expect(restored, asset);
    });

    test('an uninspected asset has no info, which differs from none', () {
      final asset = ARModelAsset.fromPath('assets/models/fox.glb');
      expect(asset.animationInfo, isNull);

      final inspected = asset.withAnimationInfo(ARModelAnimationInfo.none);
      expect(inspected.animationInfo, ARModelAnimationInfo.none);
    });

    test('tolerates malformed stored metadata', () {
      final asset = ARModelAsset.fromPath(
        'assets/models/fox.glb',
        metadata: const <String, Object?>{
          'animations': {
            'clips': [
              {'index': 'x', 'name': 7, 'durationSeconds': -1},
              'junk',
            ],
            'jointCount': 'many',
          },
        },
      );

      final restored = asset.animationInfo!;

      expect(restored.clips, hasLength(1));
      expect(restored.clips.single.name, isNull);
      expect(restored.clips.single.durationSeconds, 0);
      expect(restored.jointCount, 0);
    });

    test('the clip list cannot be changed by callers', () {
      expect(
        () => ARModelAnimationInfo.fromMap(info.toMap()).clips.add(
              info.clips.first,
            ),
        throwsUnsupportedError,
      );
    });
  });
}
