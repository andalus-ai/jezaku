part of '../ar_model_asset_cache.dart';

abstract interface class ARModelAssetByteFetcher {
  Future<List<int>> fetch(Uri uri);
}

abstract interface class ARModelAssetResponseMetadataFetcher
    implements ARModelAssetByteFetcher {
  Future<ARModelAssetFetchResult> fetchWithMetadata(Uri uri);
}

abstract interface class ARModelAssetConditionalFetcher
    implements ARModelAssetResponseMetadataFetcher {
  Future<ARModelAssetRevalidationResult> revalidate(
    Uri uri,
    ARModelAssetRevalidationRequest request,
  );
}

class ARModelAssetFetchResult {
  const ARModelAssetFetchResult({
    required this.bytes,
    this.networkMetadata,
  });

  final List<int> bytes;
  final ARModelAssetNetworkMetadata? networkMetadata;
}

class ARModelAssetRevalidationRequest {
  const ARModelAssetRevalidationRequest({
    this.eTag,
    this.lastModified,
  });

  factory ARModelAssetRevalidationRequest.fromMetadata(
    ARModelAssetNetworkMetadata? metadata,
  ) {
    return ARModelAssetRevalidationRequest(
      eTag: metadata?.eTag,
      lastModified: metadata?.lastModified,
    );
  }

  final String? eTag;
  final DateTime? lastModified;

  bool get hasValidators => eTag != null || lastModified != null;

  Map<String, String> get headers {
    final headers = <String, String>{};
    final validatorETag = eTag;
    final validatorLastModified = lastModified;
    if (validatorETag != null) {
      headers['if-none-match'] = validatorETag;
    }
    if (validatorLastModified != null) {
      headers['if-modified-since'] = HttpDate.format(
        validatorLastModified.toUtc(),
      );
    }
    return Map<String, String>.unmodifiable(headers);
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'eTag': eTag,
        'lastModified': lastModified?.toUtc().toIso8601String(),
        'headers': headers,
      };
}

class ARModelAssetRevalidationResult {
  const ARModelAssetRevalidationResult({
    this.bytes,
    this.networkMetadata,
    this.notModified = false,
  }) : assert(notModified || bytes != null);

  factory ARModelAssetRevalidationResult.fetched({
    required List<int> bytes,
    ARModelAssetNetworkMetadata? networkMetadata,
  }) {
    return ARModelAssetRevalidationResult(
      bytes: bytes,
      networkMetadata: networkMetadata,
    );
  }

  factory ARModelAssetRevalidationResult.notModified({
    ARModelAssetNetworkMetadata? networkMetadata,
  }) {
    return ARModelAssetRevalidationResult(
      networkMetadata: networkMetadata,
      notModified: true,
    );
  }

  final List<int>? bytes;
  final ARModelAssetNetworkMetadata? networkMetadata;
  final bool notModified;
}

class ARModelAssetNetworkMetadata {
  const ARModelAssetNetworkMetadata({
    this.responseUri,
    this.contentType,
    this.eTag,
    this.lastModified,
    this.contentLength,
    this.fetchedAt,
  });

  factory ARModelAssetNetworkMetadata.fromMap(Map<dynamic, dynamic> map) {
    return ARModelAssetNetworkMetadata(
      responseUri: _nullableString(map['responseUri']),
      contentType: _nullableString(map['contentType']),
      eTag: _nullableString(map['eTag']),
      lastModified: _nullableDateTime(map['lastModified']),
      contentLength: _nullableInt(map['contentLength']),
      fetchedAt: _nullableDateTime(map['fetchedAt']),
    );
  }

  final String? responseUri;
  final String? contentType;
  final String? eTag;
  final DateTime? lastModified;
  final int? contentLength;
  final DateTime? fetchedAt;

  bool get isEmpty {
    return responseUri == null &&
        contentType == null &&
        eTag == null &&
        lastModified == null &&
        contentLength == null &&
        fetchedAt == null;
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'responseUri': responseUri,
        'contentType': contentType,
        'eTag': eTag,
        'lastModified': lastModified?.toUtc().toIso8601String(),
        'contentLength': contentLength,
        'fetchedAt': fetchedAt?.toUtc().toIso8601String(),
      };

  ARModelAssetNetworkMetadata copyWith({
    String? responseUri,
    String? contentType,
    String? eTag,
    DateTime? lastModified,
    int? contentLength,
    DateTime? fetchedAt,
  }) {
    return ARModelAssetNetworkMetadata(
      responseUri: responseUri ?? this.responseUri,
      contentType: contentType ?? this.contentType,
      eTag: eTag ?? this.eTag,
      lastModified: lastModified ?? this.lastModified,
      contentLength: contentLength ?? this.contentLength,
      fetchedAt: fetchedAt ?? this.fetchedAt,
    );
  }

  ARModelAssetNetworkMetadata mergeWithFallback(
    ARModelAssetNetworkMetadata? fallback,
  ) {
    return ARModelAssetNetworkMetadata(
      responseUri: responseUri ?? fallback?.responseUri,
      contentType: contentType ?? fallback?.contentType,
      eTag: eTag ?? fallback?.eTag,
      lastModified: lastModified ?? fallback?.lastModified,
      contentLength: contentLength ?? fallback?.contentLength,
      fetchedAt: fetchedAt ?? fallback?.fetchedAt,
    );
  }
}

class HttpARModelAssetByteFetcher implements ARModelAssetConditionalFetcher {
  const HttpARModelAssetByteFetcher();

  @override
  Future<List<int>> fetch(Uri uri) async {
    return (await fetchWithMetadata(uri)).bytes;
  }

  @override
  Future<ARModelAssetFetchResult> fetchWithMetadata(Uri uri) async {
    final result = await _fetch(uri);
    final bytes = result.bytes;
    if (bytes == null) {
      throw StateError('Model download did not return bytes.');
    }
    return ARModelAssetFetchResult(
      bytes: bytes,
      networkMetadata: result.networkMetadata,
    );
  }

  @override
  Future<ARModelAssetRevalidationResult> revalidate(
    Uri uri,
    ARModelAssetRevalidationRequest request,
  ) {
    return _fetch(
      uri,
      revalidationRequest: request.hasValidators ? request : null,
    );
  }

  Future<ARModelAssetRevalidationResult> _fetch(
    Uri uri, {
    ARModelAssetRevalidationRequest? revalidationRequest,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(uri);
      for (final header in revalidationRequest?.headers.entries ??
          const Iterable<MapEntry<String, String>>.empty()) {
        request.headers.set(header.key, header.value);
      }
      final response = await request.close();
      if (response.statusCode == HttpStatus.notModified &&
          revalidationRequest != null) {
        await response.drain<void>();
        return ARModelAssetRevalidationResult.notModified(
          networkMetadata: _networkMetadataForResponse(
            response,
            uri,
            includeContentLength: false,
          ),
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Model download failed with HTTP ${response.statusCode}.',
          uri: uri,
        );
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        bytes.add(chunk);
      }
      return ARModelAssetRevalidationResult.fetched(
        bytes: bytes.takeBytes(),
        networkMetadata: _networkMetadataForResponse(
          response,
          uri,
          includeContentLength: true,
        ),
      );
    } finally {
      client.close(force: true);
    }
  }
}
