import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:jiffy/jiffy.dart';
import 'package:json_annotation/json_annotation.dart';

class WebViewCubit extends BaseCubit<WebViewState> {
  bool isLoading = false;

  final HubspotServices hubspotServices;

  WebViewCubit({required this.hubspotServices})
      : super(const WebViewState());


  Future<void> fetchInit() async {
    isLoading = true;
    if (!isClosed) {
      emit(state.copyWith(status: FetchStatus.loading));
    }

    if (!isClosed) {
      emit(state.copyWith(status: FetchStatus.success));
    }

    isLoading = false;
  }
}

final class WebViewState extends BaseState {

  const WebViewState({
    super.status,
    super.isGuestAccount,
    super.isLoggedIn,
    super.errorMessage,
  });

  WebViewState copyWith({
    FetchStatus? status,
    bool? isLoggedIn,
    bool? isGuestAccount,
    String? errorMessage,
  }) {
    return WebViewState(
      status: status ?? this.status,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuestAccount: isGuestAccount ?? this.isGuestAccount,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    ...super.props,
  ];
}
