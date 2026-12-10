import 'dart:async';

import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/models/auth_session_model.dart';
import 'package:flutterpwa/shared/models/product_model.dart';
import 'package:flutterpwa/shared/models/product_update_request.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';

class ProductsCubit extends BaseCubit<ProductsState> {
  bool isLoading = false;

  final HubspotServices hubspotServices;
  final AuthSessionService authSessionService;
  final String? productId;

  ProductsCubit({
    required this.hubspotServices,
    required this.authSessionService,
    this.productId,
  }) : super(ProductsState(productId: productId));

  /// Initialises the product view by resolving the authenticated contact's
  /// JWT claims (including offline-inspectable write permissions) and fetching
  /// the current product record from HubSpot.
  Future<void> fetchInit() async {
    isLoading = true;
    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.loading,
          clearErrorMessage: true,
          clearSaveSuccessMessage: true,
          isOfflineError: false,
        ),
      );
    }

    AppAuthSession? session = await authSessionService.getValidApiSession(
      allowNetworkRefresh: true,
    );
    session ??= await authSessionService.getValidApiSession(
      allowNetworkRefresh: false,
    );

    final bool hasSession = session != null;
    final bool canWrite = session?.contact.canWrite ?? false;
    final String? contactLabel = session?.contact.displayName;

    final String? targetProductId = state.productId;
    if (targetProductId == null || targetProductId.isEmpty) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            isLoggedIn: hasSession,
            canWrite: canWrite,
            contactLabel: contactLabel,
            errorMessage: "Missing product identifier.",
          ),
        );
      }
      isLoading = false;
      return;
    }

    try {
      final ProductModel? productModel = await hubspotServices.getProduct(
        targetProductId,
      );

      // Re-read the local JWT in case HubspotAuthInterceptor minted one during
      // the initial GET /product call.
      final AppAuthSession? postFetchSession = await authSessionService
          .getValidApiSession(allowNetworkRefresh: false);
      final AppAuthSession? effectiveSession = postFetchSession ?? session;

      if (!isClosed) {
        emit(
          state.copyWith(
            productModel: productModel,
            status: productModel != null
                ? FetchStatus.success
                : FetchStatus.failure,
            isLoggedIn: effectiveSession != null,
            canWrite: effectiveSession?.contact.canWrite ?? false,
            contactLabel: effectiveSession?.contact.displayName,
            errorMessage: productModel == null
                ? "Product $targetProductId was not found."
                : null,
          ),
        );
      }
    } on HubspotApiException catch (error, stackTrace) {
      logger.e(
        "Failed to load product $targetProductId",
        error: error,
        stackTrace: stackTrace,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            isLoggedIn: hasSession,
            canWrite: canWrite,
            contactLabel: contactLabel,
            errorMessage: error.message,
            isOfflineError: error.isOfflineOrNetworkError,
          ),
        );
      }
    } catch (error, stackTrace) {
      logger.e(
        "Unexpected error loading product $targetProductId",
        error: error,
        stackTrace: stackTrace,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            isLoggedIn: hasSession,
            canWrite: canWrite,
            contactLabel: contactLabel,
            errorMessage: "There was an unexpected error loading the product.",
          ),
        );
      }
    }

    isLoading = false;
  }

  /// Sends an authenticated, idempotent product update request to the HubSpot
  /// serverless endpoint, which verifies live write-list membership before
  /// updating CRM properties.
  Future<bool> updateProduct({
    required String name,
    required String description,
    required String price,
    required String quantity,
  }) async {
    final String? targetProductId =
        state.productId ?? state.productModel?.hsObjectId?.toString();
    if (targetProductId == null || targetProductId.isEmpty) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            errorMessage: "Cannot update product: missing product ID.",
          ),
        );
      }
      return false;
    }

    if (!isClosed) {
      emit(
        state.copyWith(
          status: FetchStatus.submitting,
          clearErrorMessage: true,
          clearSaveSuccessMessage: true,
          isOfflineError: false,
        ),
      );
    }

    final ProductUpdateRequest request = ProductUpdateRequest.create(
      productId: targetProductId,
      name: name.trim(),
      description: description.trim(),
      price: price.trim(),
      quantity: quantity.trim(),
    );

    try {
      final ProductModel updatedProduct = await hubspotServices.updateProduct(
        request,
      );

      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.success,
            productModel: updatedProduct,
            canWrite: true,
            saveSuccessMessage: "Product saved to HubSpot.",
            clearErrorMessage: true,
            isOfflineError: false,
          ),
        );
      }
      return true;
    } on HubspotApiException catch (error, stackTrace) {
      logger.w(
        "Product update rejected or failed for $targetProductId",
        error: error,
        stackTrace: stackTrace,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            canWrite: error.isForbidden ? false : state.canWrite,
            errorMessage: error.message,
            isOfflineError: error.isOfflineOrNetworkError,
            lastPendingRequest: error.isOfflineOrNetworkError ? request : null,
          ),
        );
      }
      return false;
    } catch (error, stackTrace) {
      logger.e(
        "Unexpected error updating product $targetProductId",
        error: error,
        stackTrace: stackTrace,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            status: FetchStatus.failure,
            errorMessage: "Unexpected error saving product changes.",
          ),
        );
      }
      return false;
    }
  }
}

final class ProductsState extends BaseState {
  final String? productId;
  final ProductModel? productModel;
  final bool canWrite;
  final String? contactLabel;
  final String? saveSuccessMessage;
  final bool isOfflineError;
  final ProductUpdateRequest? lastPendingRequest;

  const ProductsState({
    super.status,
    super.isGuestAccount,
    super.isLoggedIn,
    super.errorMessage,
    this.productId,
    this.productModel,
    this.canWrite = false,
    this.contactLabel,
    this.saveSuccessMessage,
    this.isOfflineError = false,
    this.lastPendingRequest,
  });

  ProductsState copyWith({
    FetchStatus? status,
    bool? isLoggedIn,
    bool? isGuestAccount,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? productId,
    ProductModel? productModel,
    bool? canWrite,
    String? contactLabel,
    String? saveSuccessMessage,
    bool clearSaveSuccessMessage = false,
    bool? isOfflineError,
    ProductUpdateRequest? lastPendingRequest,
  }) {
    return ProductsState(
      status: status ?? this.status,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuestAccount: isGuestAccount ?? this.isGuestAccount,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      productId: productId ?? this.productId,
      productModel: productModel ?? this.productModel,
      canWrite: canWrite ?? this.canWrite,
      contactLabel: contactLabel ?? this.contactLabel,
      saveSuccessMessage: clearSaveSuccessMessage
          ? null
          : (saveSuccessMessage ?? this.saveSuccessMessage),
      isOfflineError: isOfflineError ?? this.isOfflineError,
      lastPendingRequest: lastPendingRequest ?? this.lastPendingRequest,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    ...super.props,
    productId,
    productModel,
    canWrite,
    contactLabel,
    saveSuccessMessage,
    isOfflineError,
    lastPendingRequest,
  ];
}
