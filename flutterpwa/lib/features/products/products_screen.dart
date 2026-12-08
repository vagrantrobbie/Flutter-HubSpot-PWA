import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/features/products/products_cubit.dart';
import 'package:material_ui/material_ui.dart';

class ProductsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductsCubit, ProductsState>(
      listener: (context, state) {},
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: Text("Hello ${state.productId}")),
          body: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      context.replace(Routes.webView);
                    },
                    child: Text("Go To Web"),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
