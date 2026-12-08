import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/models/product_model.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:flutterpwa/app_module.dart';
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

    String? productId = state.productId;
    ProductModel? productModel;

    if (productId != null) {
      try {
        productModel = await hubspotServices.getProduct(productId);
      } catch (error, stackTrace) {
        logger.e(
          "There was an error getting the product $productId",
          error: error,
          stackTrace: stackTrace,
        );

        logger.e("Is dio? ${error is DioException}");

        if (error is DioException) {
          logger.e(
            "There was an error getting the product $productId to uri ${error.requestOptions.uri}",
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
    } else {
      ///  Do something with missing product id
    }

    logger.d("productModel = $productModel");

    if (productModel != null && !isClosed) {
      emit(
        state.copyWith(
          productModel: productModel,
          status: FetchStatus.success,
        ),
      );
    }

    if (!isClosed) {
      emit(state.copyWith(status: FetchStatus.success));
    }

    isLoading = false;
  }
}

final class ProductsState extends BaseState {
  final String? productId;
  final ProductModel? productModel;

  const ProductsState({
    super.status,
    super.isGuestAccount,
    super.isLoggedIn,
    super.errorMessage,
    this.productId,
    this.productModel,
  });

  ProductsState copyWith({
    FetchStatus? status,
    bool? isLoggedIn,
    bool? isGuestAccount,
    String? errorMessage,
    String? productId,
    ProductModel? productModel,
  }) {
    return ProductsState(
      status: status ?? this.status,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuestAccount: isGuestAccount ?? this.isGuestAccount,
      errorMessage: errorMessage ?? this.errorMessage,
      productId: productId ?? this.productId,
      productModel: productModel ?? this.productModel,
    );
  }

  @override
  List<Object?> get props => [
    ...super.props,
    productId,
    productModel,
  ];
}
