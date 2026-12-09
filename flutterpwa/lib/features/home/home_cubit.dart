import 'dart:async';

import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';

class HomeCubit extends BaseCubit<HomeState> {
  bool isLoading = false;

  final HubspotServices hubspotServices;
  final AuthSessionService authSessionService;

  HomeCubit({
    required this.hubspotServices,
    required this.authSessionService,
  }) : super(const HomeState());

  Future<void> fetchInit() async {
    isLoading = true;
    if (!isClosed) {
      emit(state.copyWith(status: FetchStatus.loading));
    }

    final bool hasSession = await authSessionService.hasStoredSession();

    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.success,
          isLoggedIn: hasSession,
        ),
      );
    }

    isLoading = false;
  }

  /// Launches the HubSpot + Okta SSO flow and stores the resulting session.
  Future<bool> loginWithSso() async {
    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.submitting,
          clearErrorMessage: true,
        ),
      );
    }

    final AuthResult result = await authSessionService.authenticateWithSso();

    if (result.wasCanceled) {
      if (!isClosed) {
        emit(state.copyWith(status: FetchStatus.initial));
      }
      return false;
    }

    if (!result.isAuthenticated) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            isLoggedIn: false,
            errorMessage: result.errorMessage,
          ),
        );
      }
      return false;
    }

    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.success,
          isLoggedIn: true,
          clearErrorMessage: true,
        ),
      );
    }
    return true;
  }

  /// Clears the stored HubSpot session cookie.
  Future<void> logout() async {
    await authSessionService.clearSession();
    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.success,
          isLoggedIn: false,
          clearErrorMessage: true,
        ),
      );
    }
  }
}

final class HomeState extends BaseState {
  const HomeState({
    super.status,
    super.isGuestAccount,
    super.isLoggedIn,
    super.errorMessage,
  });

  HomeState copyWith({
    FetchStatus? status,
    bool? isLoggedIn,
    bool? isGuestAccount,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return HomeState(
      status: status ?? this.status,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuestAccount: isGuestAccount ?? this.isGuestAccount,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    ...super.props,
  ];
}
