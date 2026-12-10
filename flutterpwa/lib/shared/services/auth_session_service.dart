import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/env.dart';
import 'package:flutterpwa/shared/models/auth_session_model.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: implementation_imports
import 'package:webview_flutter_android/src/android_webkit.g.dart'
    as android_webkit;

/// Manages HubSpot membership SSO authentication, synchronises the `__hsmem`
/// cookie with the WebView cookie store, and exchanges/persists a HubSpot-signed
/// bearer JWT for offline-capable native API calls.
class AuthSessionService implements Disposable {
  static const String callbackScheme = "flutterpwa";
  static const String hubspotDomain = "hubspot.vagrant.nz";
  static const String hubspotBaseUrl = "https://hubspot.vagrant.nz";
  static const String mobileCallbackPath = "/mobile-auth";
  static const String hsmemCookieName = "__hsmem";
  static const String jwtCookieName = "flutterpwa_jwt";
  static const String hsmemQueryParam = "hsmem";
  static const String tokenQueryParam = "token";
  static const String requestedWithHeader = "X-Requested-With";
  static const String requestedWithValue = "FlutterPWA";
  static const String _hsmemStorageKey = "hubspot_hsmem_cookie";
  static const String _apiJwtStorageKey = "hubspot_api_jwt";

  final FlutterSecureStorage _secureStorage;
  final WebViewCookieManager _cookieManager;
  final Dio _authDio;

  AuthSessionService({
    FlutterSecureStorage? secureStorage,
    WebViewCookieManager? cookieManager,
    Dio? authDio,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       _cookieManager = cookieManager ?? WebViewCookieManager(),
       _authDio =
           authDio ??
           Dio(
             BaseOptions(
               baseUrl: Env.hubspotApiBaseUrl,
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 30),
             ),
           );

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Builds the HubSpot membership login URI that redirects to the private
  /// mobile callback page once Okta SSO completes.
  Uri buildSsoLoginUri() {
    final Uri loginUri = Uri.https(
      hubspotDomain,
      "/_hcms/mem/login",
      <String, String>{
        "redirect_url": mobileCallbackPath,
      },
    );
    return loginUri;
  }

  /// Launches the system authentication session for HubSpot + Okta SSO,
  /// persists the `__hsmem` cookie, injects it into the WebView cookie store,
  /// and exchanges it for a signed HubSpot API bearer JWT.
  Future<AuthResult> authenticateWithSso() async {
    final String authUrl = buildSsoLoginUri().toString();
    logger.d("Starting HubSpot SSO authentication: $authUrl");

    try {
      final String resultUrl = await FlutterWebAuth2.authenticate(
        url: authUrl,
        callbackUrlScheme: callbackScheme,
        options: const FlutterWebAuth2Options(
          preferEphemeral: false,
        ),
      );
      logger.d("SSO callback received.");

      final Uri callbackUri = Uri.parse(resultUrl);
      final String? hsmemCookie = callbackUri.queryParameters[hsmemQueryParam];
      final String? callbackJwt = callbackUri.queryParameters[tokenQueryParam];

      if (hsmemCookie == null || hsmemCookie.isEmpty) {
        logger.w(
          "SSO callback completed without `$hsmemQueryParam` query parameter.",
        );
        return const AuthResult(
          isAuthenticated: false,
          wasCanceled: false,
          errorMessage:
              "SSO callback did not include the HubSpot __hsmem session cookie.",
        );
      }

      await _secureStorage.write(
        key: _hsmemStorageKey,
        value: hsmemCookie,
      );
      await applySessionToWebView(cookieValue: hsmemCookie);

      AppAuthSession? apiSession;
      if (callbackJwt != null && callbackJwt.isNotEmpty) {
        final AppAuthSession? decodedSession = AppAuthSession.tryDecodeJwt(
          callbackJwt,
        );
        if (decodedSession != null && !decodedSession.isExpired) {
          await _secureStorage.write(
            key: _apiJwtStorageKey,
            value: callbackJwt,
          );
          apiSession = decodedSession;
          logger.d(
            "Stored pre-exchanged HubSpot API JWT for ${decodedSession.contact.email} (canWrite=${decodedSession.contact.canWrite}).",
          );
        }
      }

      apiSession ??= await exchangeSessionForJwt(cookieValue: hsmemCookie);

      return AuthResult(
        isAuthenticated: true,
        wasCanceled: false,
        session: apiSession,
      );
    } on PlatformException catch (error, stackTrace) {
      if (error.code == "CANCELED") {
        // User dismissed the authentication sheet; treat as a benign cancel.
        logger.d("User dismissed SSO authentication sheet.");
        return const AuthResult(
          isAuthenticated: false,
          wasCanceled: true,
        );
      }
      logger.e(
        "PlatformException during SSO authentication",
        error: error,
        stackTrace: stackTrace,
      );
      return AuthResult(
        isAuthenticated: false,
        wasCanceled: false,
        errorMessage: error.message ?? "Authentication failed.",
      );
    }
  }

  /// Exchanges the stored HubSpot `__hsmem` membership cookie (or an existing
  /// valid bearer JWT) for a fresh HubSpot-signed API JWT via `/auth/session`.
  Future<AppAuthSession?> exchangeSessionForJwt({
    String? cookieValue,
    String? existingBearerToken,
  }) async {
    final String? resolvedCookie =
        cookieValue ?? await getStoredSessionCookie();
    if ((resolvedCookie == null || resolvedCookie.isEmpty) &&
        (existingBearerToken == null || existingBearerToken.isEmpty)) {
      logger.d("Cannot exchange API JWT: no stored __hsmem cookie or token.");
      return null;
    }

    final List<String> cookieParts = <String>[
      if (resolvedCookie != null && resolvedCookie.isNotEmpty)
        "$hsmemCookieName=$resolvedCookie",
      if (existingBearerToken != null && existingBearerToken.isNotEmpty)
        "$jwtCookieName=$existingBearerToken",
    ];

    final Map<String, String> headers = <String, String>{
      "Content-Type": "application/json",
      requestedWithHeader: requestedWithValue,
      if (cookieParts.isNotEmpty) "Cookie": cookieParts.join("; "),
      if (existingBearerToken != null && existingBearerToken.isNotEmpty)
        "Authorization": "Bearer $existingBearerToken",
    };

    try {
      final Response<dynamic> response = await _authDio.post<dynamic>(
        "/auth/session",
        data: const <String, dynamic>{
          "client": requestedWithValue,
        },
        options: Options(headers: headers),
      );

      final Object? rawData = response.data;
      if (rawData is! Map<String, dynamic>) {
        logger.w("Unexpected /auth/session response payload format.");
        return null;
      }

      final String? jwtToken = rawData["token"]?.toString();
      if (jwtToken == null || jwtToken.isEmpty) {
        logger.w("/auth/session response did not include a token.");
        return null;
      }

      final AppAuthSession? session = AppAuthSession.tryDecodeJwt(jwtToken);
      if (session == null || session.isExpired) {
        logger.w("/auth/session returned an unreadable or expired JWT.");
        return null;
      }

      await _secureStorage.write(
        key: _apiJwtStorageKey,
        value: jwtToken,
      );
      logger.d(
        "Exchanged HubSpot API JWT for contact ${session.contact.contactId} (canWrite=${session.contact.canWrite}).",
      );
      /// https://hubspot.vagrant.nz/_hcms/mem/saml/acs
      return session;
    } on DioException catch (error, stackTrace) {
      logger.w(
        "Unable to exchange HubSpot session for API JWT (status=${error.response?.statusCode}).",
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    } catch (error, stackTrace) {
      logger.e(
        "Unexpected error exchanging HubSpot session for API JWT",
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  /// Returns the locally decoded API JWT session without requiring network
  /// connectivity, or refreshes it automatically when online and expired/near
  /// expiry.
  Future<AppAuthSession?> getValidApiSession({
    bool allowNetworkRefresh = true,
  }) async {
    final String? storedJwt = await _secureStorage.read(key: _apiJwtStorageKey);
    final AppAuthSession? decodedSession = storedJwt != null
        ? AppAuthSession.tryDecodeJwt(storedJwt)
        : null;

    if (decodedSession != null && !decodedSession.isExpired) {
      if (allowNetworkRefresh && decodedSession.shouldRefreshSoon) {
        final AppAuthSession? refreshedSession = await exchangeSessionForJwt(
          existingBearerToken: decodedSession.token,
        );
        return refreshedSession ?? decodedSession;
      }
      return decodedSession;
    }

    if (!allowNetworkRefresh) {
      return null;
    }

    return exchangeSessionForJwt();
  }

  /// Inspects the locally cached JWT claims (works offline) to check whether
  /// the authenticated HubSpot contact belongs to the write-access list.
  Future<bool> canCurrentUserWrite({bool allowNetworkRefresh = false}) async {
    final AppAuthSession? session = await getValidApiSession(
      allowNetworkRefresh: allowNetworkRefresh,
    );
    return session?.contact.canWrite ?? false;
  }

  /// Retrieves the persisted HubSpot `__hsmem` cookie from secure storage.
  Future<String?> getStoredSessionCookie() async {
    final String? storedCookie = await _secureStorage.read(
      key: _hsmemStorageKey,
    );
    if (storedCookie == null || storedCookie.isEmpty) {
      return null;
    }
    return storedCookie;
  }

  /// Returns true when a stored HubSpot membership cookie or valid API JWT exists.
  Future<bool> hasStoredSession() async {
    final String? storedCookie = await getStoredSessionCookie();
    if (storedCookie != null && storedCookie.isNotEmpty) {
      return true;
    }
    final AppAuthSession? offlineSession = await getValidApiSession(
      allowNetworkRefresh: false,
    );
    return offlineSession != null;
  }

  /// Injects the stored (or provided) `__hsmem` cookie into the WebView cookie
  /// store so HubSpot recognises the authenticated membership user.
  Future<bool> applySessionToWebView({String? cookieValue}) async {
    final String? resolvedCookie =
        cookieValue ?? await getStoredSessionCookie();
    if (resolvedCookie == null || resolvedCookie.isEmpty) {
      logger.d("No stored HubSpot __hsmem session cookie to inject.");
      return false;
    }

    if (_isAndroid) {
      // AndroidWebViewCookieManager.setCookie passes cookie.domain without an
      // https:// scheme and percent-encodes cookie.value via Uri.encodeComponent.
      // Calling webview_flutter_android's underlying Pigeon CookieManager lets
      // us pass the full https:// URL and raw Set-Cookie attributes directly.
      final android_webkit.CookieManager androidCookies =
          android_webkit.CookieManager.instance;
      const String clearDomainCookieHeader =
          "$hsmemCookieName=; Domain=$hubspotDomain; Path=/; Max-Age=0; Secure; HttpOnly; SameSite=Lax";
      final String sessionCookieHeader =
          "$hsmemCookieName=$resolvedCookie; Path=/; Max-Age=604800; Secure; HttpOnly; SameSite=Lax";

      await androidCookies.setCookie(hubspotBaseUrl, clearDomainCookieHeader);
      await androidCookies.setCookie(hubspotBaseUrl, sessionCookieHeader);

      final String? storedCookies = await androidCookies.getCookies(
        hubspotBaseUrl,
      );
      final bool isVerified =
          storedCookies
              ?.split(";")
              .any(
                (String entry) => entry.trim().startsWith("$hsmemCookieName="),
              ) ??
          false;
      logger.d(
        "Injected __hsmem cookie via webview_flutter_android (verified=$isVerified).",
      );
      return isVerified;
    }

    await _cookieManager.setCookie(
      WebViewCookie(
        name: hsmemCookieName,
        value: resolvedCookie,
        domain: hubspotDomain,
        path: "/",
      ),
    );
    logger.d("Injected __hsmem cookie into WebView for $hubspotDomain.");
    return true;
  }

  /// Clears both the WebView cookie and the API JWT from secure storage.
  Future<void> clearSession() async {
    await _secureStorage.delete(key: _hsmemStorageKey);
    await _secureStorage.delete(key: _apiJwtStorageKey);
    await _cookieManager.clearCookies();
    logger.d(
      "Cleared HubSpot WebView cookie and API JWT from secure storage.",
    );
  }

  @override
  void dispose() {
    _authDio.close();
  }
}

class AuthResult {
  final bool isAuthenticated;
  final bool wasCanceled;
  final String? errorMessage;
  final AppAuthSession? session;

  const AuthResult({
    required this.isAuthenticated,
    required this.wasCanceled,
    this.errorMessage,
    this.session,
  });
}
