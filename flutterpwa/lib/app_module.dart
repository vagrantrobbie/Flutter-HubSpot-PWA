import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    hide ReadContext, WatchContext, SelectContext;
import 'package:flutterpwa/features/home/home_cubit.dart';
import 'package:flutterpwa/features/home/home_screen.dart';
import 'package:flutterpwa/features/products/products_cubit.dart';
import 'package:flutterpwa/features/products/products_screen.dart';
import 'package:flutterpwa/features/web_view_screen/web_view_cubit.dart';
import 'package:flutterpwa/features/web_view_screen/web_view_screen.dart';
import 'package:flutterpwa/features/not_found_screen.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';
import 'package:flutterpwa/shared/services/hubspot_services.dart';

import 'package:logger/logger.dart';

class Routes {
  static final String home = "/";
  static final String webView = "/webView";
  static final String products = "/products";
}

Module appModule({
  required HubspotServices hubspotServices,
  required AuthSessionService authSessionService,
}) {
  return createModule(
    register: (c) {
      c.addInstance<HubspotServices>(hubspotServices);
      c.addInstance<AuthSessionService>(authSessionService);

      c.route(
        "${Routes.products}/:id",
        child: (context, state) => BlocProvider(
          create: (_) => ProductsCubit(
            hubspotServices: hubspotServices,
            authSessionService: authSessionService,
            productId: state["id"],
          )..fetchInit(),
          child: const ProductsScreen(),
        ),
      );

      c.route(
        Routes.webView,
        child: (context, state) => BlocProvider(
          create: (_) => WebViewCubit(
            hubspotServices: hubspotServices,
            authSessionService: authSessionService,
          )..fetchInit(),
          child: const WebViewScreen(),
        ),
      );

      c.route(
        "/",
        transition: TransitionType.none,
        child: (context, state) => BlocProvider(
          create: (_) => HomeCubit(
            hubspotServices: hubspotServices,
            authSessionService: authSessionService,
          )..fetchInit(),
          child: const HomeScreen(),
        ),
      );

      c.route("/*", child: (context, state) => const NotFoundScreen());
    },
  );
}

/// Registers a page-scoped BLoC or Cubit: reactive via its stream, closed on unmount.
extension BlocScoped on Scoped {
  void addBloc<B extends BlocBase<Object?>>(B Function() create) =>
      addStreamable<B>(create, (b) => b.stream, (b) => b.close());
}

/// Logger package here for advanced logging
/// https://pub.dev/packages/logger
class AppLogger extends Logger {
  AppLogger();
}

AppLogger logger = AppLogger();
