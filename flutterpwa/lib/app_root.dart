import 'package:material_ui/material_ui.dart';
import 'package:flutter_modular/flutter_modular.dart';

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData baseLight = ThemeData.light(useMaterial3: true);

    return MaterialApp.router(
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      title: "",
      themeMode: ThemeMode.light,
      theme: baseLight.copyWith(
        textTheme: baseLight.textTheme.copyWith(
          //   bodySmall: baseLight.textTheme.bodySmall?.copyWith(
          //     fontFamily: "Courier New",
          //     fontSize: 10,
          //   ),
        ),
      ),
      darkTheme: ThemeData.dark(useMaterial3: true),
      routerConfig: ModularApp.routerConfigOf(context),
    );
  }
}
