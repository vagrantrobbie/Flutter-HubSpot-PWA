import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/app_root.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final GlobalKey<NavigatorState> navigator = GlobalKey();

  final HubspotServices hubspotServices = HubspotServices();

  runApp(
    ModularApp(
      navigatorKey: navigator,
      // initialRoute: Routes.webView,
      initialRoute: "${Routes.products}/something",
      module: appModule(hubspotServices: hubspotServices),
      child: const AppRoot(),
    ),
  );
}