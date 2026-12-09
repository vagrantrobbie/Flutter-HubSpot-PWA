import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: implementation_imports
import 'package:webview_flutter_android/src/android_webkit.g.dart'
    as android_webkit;

/// Manages HubSpot membership SSO authentication and synchronises the
/// `__hsmem` session cookie between secure storage and the WebView cookie jar.
class AuthSessionService implements Disposable {
  static const String callbackScheme = "flutterpwa";
  static const String hubspotDomain = "hubspot.vagrant.nz";
  static const String hubspotBaseUrl = "https://hubspot.vagrant.nz";
  static const String mobileCallbackPath = "/mobile-auth";
  static const String hsmemCookieName = "__hsmem";
  static const String hsmemQueryParam = "hsmem";
  static const String _hsmemStorageKey = "hubspot_hsmem_cookie";

  final FlutterSecureStorage _secureStorage;
  final WebViewCookieManager _cookieManager;

  AuthSessionService({
    FlutterSecureStorage? secureStorage,
    WebViewCookieManager? cookieManager,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       _cookieManager = cookieManager ?? WebViewCookieManager();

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
  /// extracts the `__hsmem` cookie from the callback URL, persists it securely,
  /// and injects it into the WebView cookie store.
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
      logger.d("SSO callback received: $resultUrl");

      final Uri callbackUri = Uri.parse(resultUrl);
      final String? hsmemCookie = callbackUri.queryParameters[hsmemQueryParam];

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

      return const AuthResult(
        isAuthenticated: true,
        wasCanceled: false,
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

  /// Returns true when a stored HubSpot membership cookie exists.
  Future<bool> hasStoredSession() async {
    final String? storedCookie = await getStoredSessionCookie();
    final bool hasCookie = storedCookie != null && storedCookie.isNotEmpty;
    return hasCookie;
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

  /// Clears the stored session cookie from secure storage and the WebView.
  Future<void> clearSession() async {
    await _secureStorage.delete(key: _hsmemStorageKey);
    await _cookieManager.clearCookies();
    logger.d("Cleared HubSpot session from secure storage and WebView.");
  }

  @override
  void dispose() {}
}

class AuthResult {
  final bool isAuthenticated;
  final bool wasCanceled;
  final String? errorMessage;

  const AuthResult({
    required this.isAuthenticated,
    required this.wasCanceled,
    this.errorMessage,
  });
}
