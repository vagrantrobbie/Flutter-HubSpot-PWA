// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProductModel _$ProductModelFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'ProductModel',
  json,
  ($checkedConvert) {
    final val = ProductModel(
      hsObjectId: $checkedConvert('hs_object_id', (v) => (v as num?)?.toInt()),
      description: $checkedConvert('description', (v) => v as String?),
      createDate: $checkedConvert('createdate', (v) => (v as num?)?.toInt()),
      hsSku: $checkedConvert('hs_sku', (v) => v as String?),
      name: $checkedConvert('name', (v) => v as String?),
      price: $checkedConvert('price', (v) => v as String?),
      quantity: $checkedConvert('quantity', (v) => v as String?),
      hsImages: $checkedConvert('hs_images', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'hsObjectId': 'hs_object_id',
    'createDate': 'createdate',
    'hsSku': 'hs_sku',
    'hsImages': 'hs_images',
  },
);

Map<String, dynamic> _$ProductModelToJson(ProductModel instance) =>
    <String, dynamic>{
      'hs_object_id': instance.hsObjectId,
      'description': instance.description,
      'createdate': instance.createDate,
      'hs_sku': instance.hsSku,
      'name': instance.name,
      'price': instance.price,
      'quantity': instance.quantity,
      'hs_images': instance.hsImages,
    };
