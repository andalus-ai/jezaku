import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';
import 'package:jejaku/features/ar_objects/services/builtin_spatial_types.dart';

/// Looks up object types by id. An id that is not registered resolves to the
/// safe fallback, never to an error and never to guessed behaviour.
class SpatialObjectTypeRegistry {
  SpatialObjectTypeRegistry({Iterable<SpatialObjectType> types = const []}) {
    types.forEach(register);
  }

  /// The types this app ships.
  factory SpatialObjectTypeRegistry.builtIn() => SpatialObjectTypeRegistry(
        types: [frameType, modelType, mascotType, milestoneType, directionType],
      );

  final Map<String, SpatialObjectType> _types = <String, SpatialObjectType>{};

  List<SpatialObjectType> get types =>
      List<SpatialObjectType>.unmodifiable(_types.values);

  /// Adds [type]. Registering an id twice is a bug, so it throws.
  void register(SpatialObjectType type) {
    if (type.isFallback) {
      throw ArgumentError.value(
        type.id,
        'type',
        'The fallback type is built in and cannot be registered.',
      );
    }
    if (_types.containsKey(type.id)) {
      throw StateError('Object type ${type.id} is already registered.');
    }
    _types[type.id] = type;
  }

  bool isKnown(String? id) => id != null && _types.containsKey(id);

  /// The type for [id], or [unknownType] when it is null, malformed or not
  /// registered.
  SpatialObjectType resolve(String? id) =>
      id == null ? unknownType : (_types[id] ?? unknownType);
}
