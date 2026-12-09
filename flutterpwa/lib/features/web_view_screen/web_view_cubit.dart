import 'dart:async';

import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';

class WebViewCubit extends BaseCubit<WebViewState> {
  bool isLoading = false;

  final HubspotServices hubspotServices;
  final AuthSessionService authSessionService;

  WebViewCubit({
    required this.hubspotServices,
    required this.authSessionService,
  }) : super(const WebViewState());

  /// Initialises the WebView session by injecting any stored HubSpot
  /// `__hsmem` cookie into the WebView cookie store before navigation begins.
  Future<void> fetchInit() async {
    isLoading = true;
    if (!isClosed) {
      emit(state.copyWith(status: FetchStatus.loading));
    }

    final bool hasAppliedCookie = await authSessionService
        .applySessionToWebView();

    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.success,
          isLoggedIn: hasAppliedCookie,
          isCookieReady: true,
        ),
      );
    }

    isLoading = false;
  }

  /// Clears the stored session cookie when the user signs out.
  Future<void> clearSession() async {
    await authSessionService.clearSession();
    if (!isClosed) {
      emit(
        state.copyWith(
          isLoggedIn: false,
        ),
      );
    }
  }
}

final class WebViewState extends BaseState {
  final bool isCookieReady;

  const WebViewState({
    super.status,
    super.isGuestAccount,
    super.isLoggedIn,
    super.errorMessage,
    this.isCookieReady = false,
  });

  WebViewState copyWith({
    FetchStatus? status,
    bool? isLoggedIn,
    bool? isGuestAccount,
    String? errorMessage,
    bool? isCookieReady,
  }) {
    return WebViewState(
      status: status ?? this.status,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuestAccount: isGuestAccount ?? this.isGuestAccount,
      errorMessage: errorMessage ?? this.errorMessage,
      isCookieReady: isCookieReady ?? this.isCookieReady,
    );
  }

  @override
  List<Object?> get props => [
    ...super.props,
    isCookieReady,
  ];
}
