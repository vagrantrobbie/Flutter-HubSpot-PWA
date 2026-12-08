import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'product_model.g.dart';

@JsonSerializable(explicitToJson: true)
class ProductModel extends Equatable {
  @JsonKey(name: 'hs_object_id')
  final int? hsObjectId;
  final String? description;
  @JsonKey(name: 'createdate')
  final int? createDate;
  @JsonKey(name: 'hs_sku')
  final String? hsSku;
  final String? name;
  final String? price;
  final String? quantity;
  @JsonKey(name: 'hs_images')
  final String? hsImages;

  const ProductModel({
    this.hsObjectId,
    this.description,
    this.createDate,
    this.hsSku,
    this.name,
    this.price,
    this.quantity,
    this.hsImages,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) =>
      _$ProductModelFromJson(json);

  Map<String, dynamic> toJson() => _$ProductModelToJson(this);

  @override
  List<Object?> get props => [
    hsObjectId,
    description,
    createDate,
    hsSku,
    name,
    price,
    quantity,
    hsImages,
  ];

  @override
  bool get stringify => true;
}
