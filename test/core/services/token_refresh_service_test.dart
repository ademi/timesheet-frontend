import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rostiq/core/services/token_refresh_service.dart';
import 'package:rostiq/core/services/token_storage.dart';

String _fakeJwt(Map<String, dynamic> payload) {
  final header = base64Url.encode(
    utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})),
  );
  final body = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$header.$body.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TokenRefreshService', () {
    late TokenStorage storage;
    late Dio plainDio;
    late TokenRefreshService service;

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      storage = TokenStorage();
      plainDio = Dio(BaseOptions(baseUrl: 'https://api.test'));
      service = TokenRefreshService(storage: storage, plainDio: plainDio);
    });

    test('refreshIfNeeded returns notNeeded for valid access token', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _futureExp()}),
        refreshToken: 'refresh',
      );

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.notNeeded);
    });

    test('refreshIfNeeded refreshes when access token is near expiry', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({
          'exp':
              DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 2))
                  .millisecondsSinceEpoch ~/
              1000,
        }),
        refreshToken: 'refresh',
      );

      plainDio.httpClientAdapter = _RefreshAdapter();

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.success);
      expect(storage.refreshToken, 'new-refresh');
    });

    test('refreshIfNeeded refreshes when access token is expired', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _pastExp()}),
        refreshToken: 'refresh',
      );

      plainDio.httpClientAdapter = _RefreshAdapter();

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.success);
      expect(storage.hasValidAccessToken, isTrue);
      expect(storage.refreshToken, 'new-refresh');
    });

    test('refreshIfNeeded clears tokens when refresh is rejected', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _pastExp()}),
        refreshToken: 'refresh',
      );

      plainDio.httpClientAdapter = _RejectRefreshAdapter();

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.invalidRefreshToken);
      expect(storage.accessToken, isNull);
      expect(storage.refreshToken, isNull);
    });

    test('refreshIfNeeded keeps tokens on transient failure', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _pastExp()}),
        refreshToken: 'refresh',
      );

      plainDio.httpClientAdapter = _NetworkErrorAdapter();

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.transientFailure);
      expect(storage.refreshToken, 'refresh');
    });

    test('refreshIfNeeded keeps tokens on 403 from refresh endpoint', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _pastExp()}),
        refreshToken: 'refresh',
      );

      plainDio.httpClientAdapter = _ForbiddenRefreshAdapter();

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.transientFailure);
      expect(storage.refreshToken, 'refresh');
    });

    test('refreshIfNeeded waits then retries once on 429', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _pastExp()}),
        refreshToken: 'refresh',
      );

      plainDio.httpClientAdapter = _RateLimitedThenOkRefreshAdapter();

      final outcome = await service.refreshIfNeeded();

      expect(outcome, TokenRefreshOutcome.success);
      expect(storage.hasValidAccessToken, isTrue);
      expect(storage.refreshToken, 'new-refresh');
    });

    test('parallel refreshIfNeeded shares one in-flight call', () async {
      await storage.persistTokens(
        accessToken: _fakeJwt({'exp': _pastExp()}),
        refreshToken: 'refresh',
      );

      final adapter = _CountingRefreshAdapter();
      plainDio.httpClientAdapter = adapter;

      final results = await Future.wait([
        service.refreshIfNeeded(),
        service.refreshIfNeeded(),
        service.refreshIfNeeded(),
      ]);

      expect(results, everyElement(TokenRefreshOutcome.success));
      expect(adapter.calls, 1);
    });

    test(
      'refreshIfNeeded returns invalidRefreshToken when refresh missing',
      () async {
        await storage.persistTokens(
          accessToken: _fakeJwt({'exp': _pastExp()}),
          refreshToken: '',
        );

        final outcome = await service.refreshIfNeeded();

        expect(outcome, TokenRefreshOutcome.invalidRefreshToken);
      },
    );

    test(
      'in-flight refresh does not restore old tenant after login replace',
      () async {
        await storage.persistTokens(
          accessToken: _fakeJwt({
            'exp': _pastExp(),
            'tenant_id': 'tenant-a',
          }),
          refreshToken: 'refresh-a',
        );

        final releaseRefresh = Completer<void>();
        plainDio.httpClientAdapter = _GatedRefreshAdapter(
          gate: releaseRefresh.future,
          accessToken: _fakeJwt({
            'exp': _futureExp(),
            'tenant_id': 'tenant-a',
          }),
          refreshToken: 'refresh-a-rotated',
        );

        final refreshFuture = service.refreshIfNeeded();

        await storage.persist(
          accessToken: _fakeJwt({
            'exp': _futureExp(),
            'tenant_id': 'tenant-b',
          }),
          refreshToken: 'refresh-b',
        );

        releaseRefresh.complete();
        final outcome = await refreshFuture;

        expect(outcome, TokenRefreshOutcome.notNeeded);
        expect(storage.refreshToken, 'refresh-b');
        expect(storage.jwtClaims?.tenantId, 'tenant-b');
      },
    );

    test(
      'in-flight refresh does not persist after logout clear',
      () async {
        await storage.persistTokens(
          accessToken: _fakeJwt({'exp': _pastExp(), 'tenant_id': 'tenant-a'}),
          refreshToken: 'refresh-a',
        );

        final releaseRefresh = Completer<void>();
        plainDio.httpClientAdapter = _GatedRefreshAdapter(
          gate: releaseRefresh.future,
          accessToken: _fakeJwt({
            'exp': _futureExp(),
            'tenant_id': 'tenant-a',
          }),
          refreshToken: 'refresh-a-rotated',
        );

        final refreshFuture = service.refreshIfNeeded();
        await storage.clear();
        releaseRefresh.complete();

        final outcome = await refreshFuture;

        expect(outcome, TokenRefreshOutcome.invalidRefreshToken);
        expect(storage.accessToken, isNull);
        expect(storage.refreshToken, isNull);
      },
    );
  });
}

int _futureExp() =>
    DateTime.now()
        .toUtc()
        .add(const Duration(hours: 1))
        .millisecondsSinceEpoch ~/
    1000;

int _pastExp() =>
    DateTime.now()
        .toUtc()
        .subtract(const Duration(hours: 1))
        .millisecondsSinceEpoch ~/
    1000;

class _GatedRefreshAdapter implements HttpClientAdapter {
  _GatedRefreshAdapter({
    required this.gate,
    required this.accessToken,
    required this.refreshToken,
  });

  final Future<void> gate;
  final String accessToken;
  final String refreshToken;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await gate;
    final body = jsonEncode({
      'access_token': accessToken,
      'refresh_token': refreshToken,
      'token_type': 'bearer',
    });
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _RefreshAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = jsonEncode({
      'access_token': _fakeJwt({'exp': _futureExp()}),
      'refresh_token': 'new-refresh',
      'token_type': 'bearer',
    });
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _RejectRefreshAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{"detail":"invalid"}',
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _ForbiddenRefreshAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{"detail":"forbidden"}',
      403,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _NetworkErrorAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
    );
  }
}

class _RateLimitedThenOkRefreshAdapter implements HttpClientAdapter {
  var _calls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    _calls++;
    if (_calls == 1) {
      return ResponseBody.fromString(
        '{"message":"Rate limit exceeded","retry_after":0}',
        429,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
          'retry-after': ['0'],
        },
      );
    }
    final body = jsonEncode({
      'access_token': _fakeJwt({'exp': _futureExp()}),
      'refresh_token': 'new-refresh',
      'token_type': 'bearer',
    });
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _CountingRefreshAdapter implements HttpClientAdapter {
  var calls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final body = jsonEncode({
      'access_token': _fakeJwt({'exp': _futureExp()}),
      'refresh_token': 'new-refresh',
      'token_type': 'bearer',
    });
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
