import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/features/products/products_cubit.dart';
import 'package:flutterpwa/shared/models/product_model.dart';
import 'package:material_ui/material_ui.dart';

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductsCubit, ProductsState>(
      listener: (context, state) {},
      builder: (context, state) {
        ProductModel? productModel = state.productModel;
        print(productModel?.hsObjectId);
        print(productModel?.hsImages);

        String? hsImage = productModel?.hsImages;
        bool hasImage = hsImage != null && hsImage.isNotEmpty;

        return Scaffold(
          appBar: AppBar(title: Text("Native View")),
          body: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Row(
                  children: [
                    Text("Product id = ${state.productId}")
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      color: Colors.grey.withValues(alpha: 0.2),
                      child: hasImage
                          ? CachedNetworkImage(
                              imageUrl: hsImage,
                              fit: BoxFit.fitHeight,
                            )
                          : SizedBox(),
                    ),
                  ),
                ),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [],
              ),
            ],
          ),
        );
      },
    );
  }
}
