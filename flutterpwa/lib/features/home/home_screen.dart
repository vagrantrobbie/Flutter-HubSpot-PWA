import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _onTapLoginSSO(BuildContext context) async {
    logger.d("_onTapLoginSSO");

    const String callbackScheme = "flutterpwa";
    const String authUrl = "https://hubspot.vagrant.nz/_hcms/mem/login";

    try {
      final String resultUrl = await FlutterWebAuth2.authenticate(
        url: authUrl,
        callbackUrlScheme: callbackScheme,
        options: const FlutterWebAuth2Options(
          preferEphemeral: false,
        ),
      );
      logger.d("resultUrl = $resultUrl");
      context.replace(Routes.webView);
      // Inspect resultUrl if a token or state is returned
    } on PlatformException catch (e) {
      if (e.code == "CANCELED") {
        // User dismissed the ASWebAuthenticationSession sheet
        return;
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Hello  Home")),
      body: Column(
        spacing: 24,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                onPressed: () => _onTapLoginSSO(context),
                child: Text("Login SSO"),
              ),
            ],
          ),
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
  }
}
