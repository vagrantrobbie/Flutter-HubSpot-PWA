import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:jiffy/jiffy.dart';
import 'package:json_annotation/json_annotation.dart';

class HomeCubit extends BaseCubit<HomeState> {
  bool isLoading = false;

  final HubspotServices hubspotServices;

  HomeCubit({required this.hubspotServices})
      : super(const HomeState());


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
  }) {
    return HomeState(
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
