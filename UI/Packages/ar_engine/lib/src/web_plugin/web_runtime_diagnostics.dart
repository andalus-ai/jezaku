part of '../../ar_engine_web.dart';

/// Tracks web renderer runtime state and publishes a JSON-friendly snapshot.
///
/// Apps and browser tooling can read `window.__arEngineWebDiagnostics` to
/// inspect Three.js availability, model loader outcomes, fallback usage, and
/// texture cache behavior without depending on a Flutter method channel.
class _WebRuntimeDiagnostics {
  _WebRuntimeDiagnostics() {
    reset();
  }

  final _values = <String, Object?>{};

  Map<String, Object?> get snapshot =>
      Map<String, Object?>.unmodifiable(_values);

  void reset({bool sessionActive = false}) {
    _values
      ..clear()
      ..addAll(<String, Object?>{
        'source': 'web',
        'sessionActive': sessionActive,
        'sessionReconfigured': 0,
        'threeAvailable': false,
        'gltfLoaderAvailable': false,
        'objLoaderAvailable': false,
        'textureLoaderAvailable': false,
        'nodesAdded': 0,
        'nodesUpdated': 0,
        'nodesRemoved': 0,
        'nodesRendered': 0,
        'nodesSkippedMissingThree': 0,
        'modelLoadStarted': 0,
        'modelLoadSucceeded': 0,
        'modelLoadFailed': 0,
        'modelFallbackUsed': 0,
        'modelCacheHits': 0,
        'modelCacheSize': 0,
        'modelStaleCallbacksIgnored': 0,
        'textureLoadStarted': 0,
        'textureLoadSucceeded': 0,
        'textureLoadFailed': 0,
        'textureBytesMissing': 0,
        'textureCacheHits': 0,
        'textureCacheSize': 0,
        'lastNodeStatus': null,
        'lastModelNodeId': null,
        'lastModelUrl': null,
        'lastModelStatus': null,
        'lastModelError': null,
      });
    _touch();
    _publish();
  }

  void increment(String key, [int delta = 1]) {
    _values[key] = ((_values[key] as int?) ?? 0) + delta;
    _touch();
    _publish();
  }

  void setSessionActive(bool isActive) {
    setValue('sessionActive', isActive);
  }

  void setValue(String key, Object? value) {
    _values[key] = value;
    _touch();
    _publish();
  }

  void setValues(Map<String, Object?> values) {
    _values.addAll(values);
    _touch();
    _publish();
  }

  void recordThreeAvailability(Object? three) {
    setValues(<String, Object?>{
      'threeAvailable': three != null,
      'gltfLoaderAvailable': _hasConstructor(three, 'GLTFLoader'),
      'objLoaderAvailable': _hasConstructor(three, 'OBJLoader'),
      'textureLoaderAvailable': _hasConstructor(three, 'TextureLoader'),
    });
  }

  void _touch() {
    _values['lastUpdatedAt'] = DateTime.now().toUtc().toIso8601String();
  }

  void _publish() {
    setProperty(
      web.window,
      '__arEngineWebDiagnostics',
      Map<String, Object?>.from(_values),
    );
  }

  bool _hasConstructor(Object? three, String constructorName) {
    if (three == null) return false;
    return getProperty(three, constructorName) != null ||
        getProperty(web.window, constructorName) != null;
  }
}
