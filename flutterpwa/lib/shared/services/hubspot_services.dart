import 'package:dio/dio.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/shared/models/product_model.dart';
import 'package:flutterpwa/shared/models/product_update_request.dart';

/// Communicates with HubSpot Developer Project serverless endpoints using
/// authenticated requests and idempotency headers.
class HubspotServices implements Disposable {
  static const String idempotencyHeader = "X-Idempotency-Key";

  final Dio _dio;

  HubspotServices(Dio dio) : _dio = dio;

  Future<ProductModel?> getProduct(String productId) async {
    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        "/product",
        queryParameters: <String, dynamic>{"id": productId},
      );
      final Object? rawResponse = response.data;
      if (rawResponse is! Map<String, dynamic>) {
        return null;
      }

      final Map<String, dynamic>? body =
          rawResponse["data"] as Map<String, dynamic>?;
      final Map<String, dynamic>? crm = body?["CRM"] as Map<String, dynamic>?;
      final Map<String, dynamic>? product =
          crm?["product"] as Map<String, dynamic>?;

      if (product == null) {
        return null;
      }

      return ProductModel.fromJson(product);
    } on DioException catch (error) {
      throw HubspotApiException.fromDioException(
        error,
        fallbackMessage: "Unable to load product $productId.",
      );
    }
  }

  /// Submits an authenticated product update to `POST /product`.
  ///
  /// Uses `POST` rather than `PATCH` because HubSpot's Cloudflare edge blocks
  /// `PATCH` requests on custom CMS domains with `403 Request Forbidden`.
  Future<ProductModel> updateProduct(ProductUpdateRequest request) async {
    try {
      final Response<dynamic> response = await _dio.post<dynamic>(
        "/product",
        data: request.toJson(),
        options: Options(
          headers: <String, String>{
            idempotencyHeader: request.submissionId,
          },
        ),
      );

      final Object? rawResponse = response.data;
      if (rawResponse is! Map<String, dynamic>) {
        throw const HubspotApiException(
          message: "Unexpected response format from HubSpot.",
        );
      }

      final Map<String, dynamic>? data =
          rawResponse["data"] as Map<String, dynamic>?;
      final Map<String, dynamic>? product =
          (data?["product"] as Map<String, dynamic>?) ??
          (rawResponse["product"] as Map<String, dynamic>?);

      if (product == null) {
        throw const HubspotApiException(
          message: "HubSpot did not return the updated product record.",
        );
      }

      logger.d(
        "Updated HubSpot product ${request.productId} (submissionId=${request.submissionId}).",
      );
      return ProductModel.fromJson(product);
    } on DioException catch (error) {
      throw HubspotApiException.fromDioException(
        error,
        fallbackMessage: "Unable to update product ${request.productId}.",
      );
    }
  }

  @override
  void dispose() {}
}

/// Structured exception describing authentication, authorisation, and network
/// failures so callers (and future offline queues) can react appropriately.
class HubspotApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isOfflineOrNetworkError;

  const HubspotApiException({
    required this.message,
    this.statusCode,
    this.isOfflineOrNetworkError = false,
  });

  bool get isUnauthorized => statusCode == 401;

  bool get isForbidden => statusCode == 403;

  factory HubspotApiException.fromDioException(
    DioException error, {
    required String fallbackMessage,
  }) {
    final int? statusCode = error.response?.statusCode;
    final bool isNetworkFailure =
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;

    if (isNetworkFailure) {
      return const HubspotApiException(
        message:
            "No stable network connection. Please retry once back online.",
        isOfflineOrNetworkError: true,
      );
    }

    String? serverErrorMessage;
    final Object? responseData = error.response?.data;
    if (responseData is Map<String, dynamic>) {
      serverErrorMessage =
          responseData["error"]?.toString() ??
          responseData["message"]?.toString();
    }

    if (statusCode == 401) {
      return HubspotApiException(
        statusCode: 401,
        message:
            serverErrorMessage ??
            "Your session has expired. Please sign in via SSO again.",
      );
    }

    if (statusCode == 403) {
      return HubspotApiException(
        statusCode: 403,
        message:
            serverErrorMessage ??
            "Your HubSpot contact does not have write access.",
      );
    }

    return HubspotApiException(
      statusCode: statusCode,
      message: serverErrorMessage ?? fallbackMessage,
    );
  }

  @override
  String toString() =>
      "HubspotApiException(statusCode: $statusCode, isOffline: $isOfflineOrNetworkError, message: $message)";
}
