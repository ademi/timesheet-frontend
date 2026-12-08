import 'package:dio/dio.dart';

import '../../models/auth/auth_error_model.dart';
import '../../models/auth/auth_token_model.dart';
import '../../models/auth/first_login_request_model.dart';
import '../../models/auth/login_request_model.dart';
import '../../models/auth/logout_request_model.dart';
import '../../models/auth/logout_response_model.dart';
import '../../models/auth/me_context_model.dart';
import '../../models/auth/refresh_request_model.dart';
import '../../models/auth/switch_tenant_request_model.dart';

/// Outcome of `POST /v1/auth/refresh` without throwing across an async gap.
///
/// Throwing from [executeRefreshRequest] pauses the Dart debugger's
/// "Uncaught Exceptions" break mode even when [TokenRefreshService] would
/// catch the error on the next microtask. Returning a result keeps silent
/// refresh silent under the debugger.
class RefreshAttempt {
  const RefreshAttempt._({this.tokens, this.error});

  const RefreshAttempt.success(AuthTokenModel tokens)
    : this._(tokens: tokens, error: null);

  const RefreshAttempt.failure(DioException error)
    : this._(tokens: null, error: error);

  final AuthTokenModel? tokens;
  final DioException? error;

  bool get isSuccess => tokens != null;
}

/// Shared refresh call used by [AuthInterceptor] and [AuthRemoteDataSource].
///
/// Never throws: HTTP failures and transport errors become [RefreshAttempt.failure].
Future<RefreshAttempt> executeRefreshRequest(
  Dio plainDio,
  String refreshToken,
) async {
  final request = RefreshRequestModel(refreshToken: refreshToken);
  try {
    final response = await plainDio.post<dynamic>(
      '/v1/auth/refresh',
      data: request.toJson(),
      options: Options(
        // Handle 4xx/5xx ourselves so Dio does not throw (debugger pause).
        validateStatus: (status) => status != null && status < 600,
      ),
    );
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300) {
      final raw = response.data;
      if (raw is! Map) {
        return RefreshAttempt.failure(
          DioException(
            requestOptions: response.requestOptions,
            response: response,
            message: 'Empty refresh response',
            type: DioExceptionType.badResponse,
          ),
        );
      }
      try {
        return RefreshAttempt.success(
          AuthTokenModel.fromJson(Map<String, dynamic>.from(raw)),
        );
      } catch (e, st) {
        return RefreshAttempt.failure(
          DioException(
            requestOptions: response.requestOptions,
            response: response,
            error: e,
            stackTrace: st,
            message: 'Invalid refresh response',
            type: DioExceptionType.badResponse,
          ),
        );
      }
    }
    return RefreshAttempt.failure(
      DioException(
        requestOptions: response.requestOptions,
        response: response,
        message: 'Refresh failed with status $status',
        type: DioExceptionType.badResponse,
      ),
    );
  } on DioException catch (e) {
    return RefreshAttempt.failure(e);
  } catch (e, st) {
    return RefreshAttempt.failure(
      DioException(
        requestOptions: RequestOptions(path: '/v1/auth/refresh'),
        error: e,
        stackTrace: st,
        message: 'Refresh request failed',
        type: DioExceptionType.unknown,
      ),
    );
  }
}

class AuthRemoteDataSource {
  AuthRemoteDataSource({required Dio plainDio, required Dio authenticatedDio})
    : _plainDio = plainDio,
      _authenticatedDio = authenticatedDio;

  final Dio _plainDio;
  final Dio _authenticatedDio;

  Future<AuthTokenModel> login(LoginRequestModel request) async {
    try {
      final response = await _plainDio.post<Map<String, dynamic>>(
        '/v1/auth/login',
        data: request.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw DioException(
          requestOptions: response.requestOptions,
          message: 'Empty login response',
        );
      }
      return AuthTokenModel.fromJson(data);
    } on DioException catch (e) {
      final authErr = parseAuthError(e);
      if (authErr != null) throw authErr;
      rethrow;
    }
  }

  Future<AuthTokenModel> refresh(RefreshRequestModel request) async {
    final attempt = await executeRefreshRequest(
      _plainDio,
      request.refreshToken,
    );
    final tokens = attempt.tokens;
    if (tokens != null) return tokens;
    throw attempt.error!;
  }

  Future<LogoutResponseModel> logout(LogoutRequestModel request) async {
    // Logout is a public revoke-by-refresh-token call. Using authenticated
    // Dio would 401-refresh the session we are trying to end.
    final response = await _plainDio.post<Map<String, dynamic>>(
      '/v1/auth/logout',
      data: request.toJson(),
    );
    final data = response.data;
    if (data == null) {
      throw DioException(
        requestOptions: response.requestOptions,
        message: 'Empty logout response',
      );
    }
    return LogoutResponseModel.fromJson(data);
  }

  Future<void> completeFirstLogin(FirstLoginRequestModel request) async {
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        '/v1/auth/complete_first_login',
        data: request.toJson(),
      );
      if (response.data == null) {
        throw DioException(
          requestOptions: response.requestOptions,
          message: 'Empty complete_first_login response',
        );
      }
    } on DioException catch (e) {
      final authErr = parseAuthError(e);
      if (authErr != null) throw authErr;
      rethrow;
    }
  }

  /// Public magic-link consume: `POST /v1/auth/reset_password`.
  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    try {
      await _plainDio.post<Map<String, dynamic>>(
        '/v1/auth/reset_password',
        data: {'token': token, 'new_password': newPassword},
      );
    } on DioException catch (e) {
      final authErr = parseAuthError(e);
      if (authErr != null) throw authErr;
      rethrow;
    }
  }

  Future<AuthTokenModel> switchTenant(SwitchTenantRequestModel request) async {
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        '/v1/auth/switch-tenant',
        data: request.toJson(),
      );
      final data = response.data;
      if (data == null) {
        throw DioException(
          requestOptions: response.requestOptions,
          message: 'Empty switch-tenant response',
        );
      }
      return AuthTokenModel.fromJson(data);
    } on DioException catch (e) {
      final authErr = parseAuthError(e);
      if (authErr != null) throw authErr;
      rethrow;
    }
  }

  Future<MeContextModel> getMeContext() async {
    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(
        '/v1/auth/me/context',
      );
      final data = response.data;
      if (data == null) {
        throw DioException(
          requestOptions: response.requestOptions,
          message: 'Empty me/context response',
        );
      }
      return MeContextModel.fromJson(data);
    } on DioException catch (e) {
      final authErr = parseAuthError(e);
      if (authErr != null) throw authErr;
      rethrow;
    }
  }
}

AuthErrorModel? parseAuthError(DioException e) {
  final data = e.response?.data;
  if (data is Map<String, dynamic>) {
    return AuthErrorModel.fromJson(data);
  }
  return null;
}
