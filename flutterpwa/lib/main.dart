import 'package:dio/dio.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/app_root.dart';
import 'package:flutterpwa/env.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final Dio dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
      baseUrl: Env.hubspotApiBaseUrl,
    ),
  );

  final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();

  final HubspotServices hubspotServices = HubspotServices(dio);
  final AuthSessionService authSessionService = AuthSessionService();

  runApp(
    ModularApp(
      navigatorKey: navigator,
      // initialRoute: Routes.webView,
      // initialRoute: "${Routes.products}/something",
      module: appModule(
        hubspotServices: hubspotServices,
        authSessionService: authSessionService,
      ),
      child: const AppRoot(),
    ),
  );
}
