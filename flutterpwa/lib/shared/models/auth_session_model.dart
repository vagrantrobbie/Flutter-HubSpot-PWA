import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:equatable/equatable.dart';

/// Represents the authenticated HubSpot contact claims embedded in the
/// mobile session JWT so permissions remain inspectable while offline.
class AuthenticatedContact extends Equatable {
  final String contactId;
  final String email;
  final String? firstName;
  final String? lastName;
  final bool canWrite;

  const AuthenticatedContact({
    required this.contactId,
    required this.email,
    required this.canWrite,
    this.firstName,
    this.lastName,
  });

  String get displayName {
    final List<String> parts = <String>[
      if (firstName != null && firstName!.trim().isNotEmpty) firstName!.trim(),
      if (lastName != null && lastName!.trim().isNotEmpty) lastName!.trim(),
    ];
    if (parts.isNotEmpty) {
      return parts.join(" ");
    }
    if (email.trim().isNotEmpty) {
      return email.trim();
    }
    return "Okta SSO";
  }

  @override
  List<Object?> get props => <Object?>[
    contactId,
    email,
    firstName,
    lastName,
    canWrite,
  ];
}

/// Holds the HubSpot-signed bearer JWT and decoded expiry/contact claims used
/// to authenticate native Flutter API calls and evaluate offline readiness.
class AppAuthSession extends Equatable {
  static const Duration _proactiveRefreshWindow = Duration(hours: 24);

  final String token;
  final DateTime expiresAt;
  final AuthenticatedContact contact;

  const AppAuthSession({
    required this.token,
    required this.expiresAt,
    required this.contact,
  });

  /// Returns true when the token's expiry timestamp has passed locally.
  bool get isExpired {
    final DateTime nowUtc = DateTime.now().toUtc();
    return !nowUtc.isBefore(expiresAt);
  }

  /// Returns true when the token is nearing expiry and should be refreshed
  /// proactively while network connectivity is available.
  bool get shouldRefreshSoon {
    final DateTime refreshThreshold = DateTime.now().toUtc().add(
      _proactiveRefreshWindow,
    );
    return !refreshThreshold.isBefore(expiresAt);
  }

  /// Decodes a HubSpot-signed JWT locally without network access so offline
  /// screens can inspect token expiry and contact write permissions.
  ///
  /// Cryptographic signature verification is always enforced server-side by
  /// the HubSpot serverless functions using `MOBILE_APP_JWT_SECRET`.
  static AppAuthSession? tryDecodeJwt(String token) {
    if (token.trim().isEmpty) {
      return null;
    }
    try {
      final JWT decoded = JWT.decode(token);
      final Object? rawPayload = decoded.payload;
      if (rawPayload is! Map<dynamic, dynamic>) {
        return null;
      }

      final Object? rawExp = rawPayload["exp"];
      final Object? rawSub = rawPayload["sub"];
      if (rawExp is! num || rawSub == null) {
        return null;
      }

      final String contactId = rawSub.toString().trim();
      if (contactId.isEmpty) {
        return null;
      }

      final DateTime expiresAt = DateTime.fromMillisecondsSinceEpoch(
        (rawExp * 1000).toInt(),
        isUtc: true,
      );
      final String email = (rawPayload["email"] ?? "").toString();
      final String? firstName = rawPayload["firstName"]?.toString();
      final String? lastName = rawPayload["lastName"]?.toString();
      final bool canWrite = rawPayload["canWrite"] == true;

      final AuthenticatedContact contact = AuthenticatedContact(
        contactId: contactId,
        email: email,
        firstName: firstName,
        lastName: lastName,
        canWrite: canWrite,
      );

      return AppAuthSession(
        token: token,
        expiresAt: expiresAt,
        contact: contact,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  List<Object?> get props => <Object?>[
    token,
    expiresAt,
    contact,
  ];
}
