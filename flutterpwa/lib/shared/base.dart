import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

abstract class BaseCubit<S> extends Cubit<S> {
  BaseCubit(super.initialState);
}

abstract class BaseState extends Equatable {
  final FetchStatus status;
  final bool? isLoggedIn;
  final bool? isGuestAccount;
  final String? errorMessage;

  const BaseState({
    this.status = FetchStatus.initial,
    this.isLoggedIn,
    this.isGuestAccount,
    this.errorMessage,
  });

  @override
  List<Object?> get props => [
    status,
    isLoggedIn,
    isGuestAccount,
    errorMessage,
  ];
}

enum FetchStatus {
  initial,
  success,
  failure,
  loading,
  submitting,
}
