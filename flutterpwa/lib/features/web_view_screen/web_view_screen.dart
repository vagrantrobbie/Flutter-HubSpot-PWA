import 'package:flutterpwa/app_module.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_modular/flutter_modular.dart';

class WebViewScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Hello Web")),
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
