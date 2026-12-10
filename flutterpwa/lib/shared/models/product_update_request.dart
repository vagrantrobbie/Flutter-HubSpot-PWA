import 'dart:math';

import 'package:equatable/equatable.dart';

/// Represents a serialisable product mutation payload carrying an idempotency
/// key and client submission timestamp so retries over unstable connections
/// (and future offline sync queues) remain safe and traceable.
class ProductUpdateRequest extends Equatable {
  final String productId;
  final String submissionId;
  final DateTime clientSubmittedAt;
  final String? name;
  final String? description;
  final String? price;
  final String? quantity;

  const ProductUpdateRequest({
    required this.productId,
    required this.submissionId,
    required this.clientSubmittedAt,
    this.name,
    this.description,
    this.price,
    this.quantity,
  });

  factory ProductUpdateRequest.create({
    required String productId,
    String? name,
    String? description,
    String? price,
    String? quantity,
  }) {
    return ProductUpdateRequest(
      productId: productId,
      submissionId: generateIdempotencyKey(),
      clientSubmittedAt: DateTime.now().toUtc(),
      name: name,
      description: description,
      price: price,
      quantity: quantity,
    );
  }

  /// Generates a cryptographically strong RFC 4122 v4 UUID used as the
  /// `X-Idempotency-Key` header and `submissionId` body field.
  static String generateIdempotencyKey() {
    final Random secureRandom = Random.secure();
    final List<int> bytes = List<int>.generate(
      16,
      (int _) => secureRandom.nextInt(256),
    );

    // Set version 4 and RFC 4122 variant bits.
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final StringBuffer buffer = StringBuffer();
    for (int index = 0; index < bytes.length; index++) {
      if (index == 4 || index == 6 || index == 8 || index == 10) {
        buffer.write("-");
      }
      buffer.write(bytes[index].toRadixString(16).padLeft(2, "0"));
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> properties = <String, dynamic>{
      if (name != null) "name": name,
      if (description != null) "description": description,
      if (price != null) "price": price,
      if (quantity != null) "quantity": quantity,
    };

    return <String, dynamic>{
      "productId": productId,
      "submissionId": submissionId,
      "clientSubmittedAt": clientSubmittedAt.toIso8601String(),
      "properties": properties,
    };
  }

  factory ProductUpdateRequest.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> properties =
        (json["properties"] as Map<String, dynamic>?) ?? <String, dynamic>{};

    return ProductUpdateRequest(
      productId: json["productId"].toString(),
      submissionId: json["submissionId"].toString(),
      clientSubmittedAt: DateTime.parse(json["clientSubmittedAt"].toString()),
      name: properties["name"]?.toString(),
      description: properties["description"]?.toString(),
      price: properties["price"]?.toString(),
      quantity: properties["quantity"]?.toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    productId,
    submissionId,
    clientSubmittedAt,
    name,
    description,
    price,
    quantity,
  ];
}
