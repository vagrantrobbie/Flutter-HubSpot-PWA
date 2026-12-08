import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:jiffy/jiffy.dart';
import 'package:json_annotation/json_annotation.dart';

class ProductsCubit extends BaseCubit<ProductsState> {
  bool isLoading = false;

  final HubspotServices hubspotServices;
  final String? productId;

  ProductsCubit({
    required this.hubspotServices,
    this.productId,
  }) : super(ProductsState(productId: productId));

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

final class ProductsState extends BaseState {
  final String? productId;

  const ProductsState({
    super.status,
    super.isGuestAccount,
    super.isLoggedIn,
    super.errorMessage,
    this.productId,
  });

  ProductsState copyWith({
    FetchStatus? status,
    bool? isLoggedIn,
    bool? isGuestAccount,
    String? errorMessage,
    String? productId,
  }) {
    return ProductsState(
      status: status ?? this.status,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuestAccount: isGuestAccount ?? this.isGuestAccount,
      errorMessage: errorMessage ?? this.errorMessage,
      productId: productId ?? this.productId,
    );
  }

  @override
  List<Object?> get props => [
    ...super.props,
    productId,
  ];
}
