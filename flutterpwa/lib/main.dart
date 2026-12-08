import 'package:dio/dio.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/env.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/app_root.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  Dio dio = Dio(
    BaseOptions(
      connectTimeout: Duration(seconds: 15),
      receiveTimeout: Duration(seconds: 60),
      sendTimeout: Duration(seconds: 60),
      baseUrl: Env.hubspotApiBaseUrl,
    ),
  );

  final GlobalKey<NavigatorState> navigator = GlobalKey();

  final HubspotServices hubspotServices = HubspotServices(dio);

  runApp(
    ModularApp(
      navigatorKey: navigator,
      // initialRoute: Routes.webView,
      // initialRoute: "${Routes.products}/something",
      module: appModule(hubspotServices: hubspotServices),
      child: const AppRoot(),
    ),
  );
}
