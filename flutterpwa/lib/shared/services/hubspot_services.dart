import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/shared/models/product_model.dart';
import 'package:flutterpwa/app_module.dart';

class HubspotServices implements Disposable {
  final Dio _dio;

  HubspotServices(Dio dio) : _dio = dio;

  Future<ProductModel?> getProduct(String productId) async {
    final Response response = await _dio.get(
      "/product",
      queryParameters: {"id": productId},
    );
    final Map<String, dynamic>? body = response.data["data"];
    final Map<String, dynamic>? crm = body?["CRM"] as Map<String, dynamic>?;
    final Map<String, dynamic>? product =
        crm?["product"] as Map<String, dynamic>?;

    logger.d(body);
    logger.d(body);
    logger.d(product);

    if (product == null) {
      return null;
    }
    logger.d("Has the product");

    return ProductModel.fromJson(product);
  }

  @override
  void dispose() {}
}
