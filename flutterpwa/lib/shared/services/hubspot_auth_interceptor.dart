import 'package:dio/dio.dart';
import 'package:flutterpwa/shared/models/auth_session_model.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';

/// Serialises authentication header injection and transparent 401 token
/// refresh across outgoing requests to HubSpot serverless endpoints.
class HubspotAuthInterceptor extends QueuedInterceptorsWrapper {
  static const String _retriedExtraKey = "hubspot_retried_auth";

  final AuthSessionService authSessionService;
  final Dio dio;

  HubspotAuthInterceptor({
    required this.authSessionService,
    required this.dio,
  });

  String _buildCookieHeader({
    String? jwtToken,
    String? hsmemCookie,
  }) {
    final List<String> cookieParts = <String>[
      if (jwtToken != null && jwtToken.isNotEmpty)
        "${AuthSessionService.jwtCookieName}=$jwtToken",
      if (hsmemCookie != null && hsmemCookie.isNotEmpty)
        "${AuthSessionService.hsmemCookieName}=$hsmemCookie",
    ];
    return cookieParts.join("; ");
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers[AuthSessionService.requestedWithHeader] =
        AuthSessionService.requestedWithValue;

    final AppAuthSession? session = await authSessionService.getValidApiSession(
      allowNetworkRefresh: true,
    );
    final String? storedCookie = await authSessionService
        .getStoredSessionCookie();

    if (session != null) {
      options.headers["Authorization"] = "Bearer ${session.token}";
    }

    final String cookieHeader = _buildCookieHeader(
      jwtToken: session?.token,
      hsmemCookie: storedCookie,
    );
    if (cookieHeader.isNotEmpty) {
      options.headers["Cookie"] = cookieHeader;
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final int? statusCode = err.response?.statusCode;
    final bool hasAlreadyRetried =
        err.requestOptions.extra[_retriedExtraKey] == true;

    if (statusCode == 401 && !hasAlreadyRetried) {
      final AppAuthSession? refreshedSession = await authSessionService
          .exchangeSessionForJwt();

      if (refreshedSession != null) {
        final String? storedCookie = await authSessionService
            .getStoredSessionCookie();
        final RequestOptions retryOptions = err.requestOptions;
        retryOptions.extra[_retriedExtraKey] = true;
        retryOptions.headers["Authorization"] =
            "Bearer ${refreshedSession.token}";
        retryOptions.headers["Cookie"] = _buildCookieHeader(
          jwtToken: refreshedSession.token,
          hsmemCookie: storedCookie,
        );

        try {
          final Response<dynamic> retryResponse = await dio.fetch<dynamic>(
            retryOptions,
          );
          handler.resolve(retryResponse);
          return;
        } on DioException catch (retryError) {
          handler.next(retryError);
          return;
        }
      }
    }

    handler.next(err);
  }
}
