import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:material_ui/material_ui.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Hello Not Found")),
      body: Column(
        children: [
          ElevatedButton(
            onPressed: () {
              context.replace(Routes.home);
            },
            child: Text("Go To Home"),
          ),
        ],
      ),
    );
  }
}
