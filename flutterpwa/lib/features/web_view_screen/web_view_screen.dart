import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/features/web_view_screen/web_view_cubit.dart';
import 'package:flutterpwa/shared/services/auth_session_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _hasLoadedInitialRequest = false;

  void _onTapProduct(BuildContext context, JavaScriptMessage message) {
    logger.d("On Button Pressed");
    logger.d(message);
    logger.d(jsonDecode(message.message));
    try {
      final Map<String, dynamic> payload =
          jsonDecode(message.message) as Map<String, dynamic>;
      final Object? productId = payload["id"];
      logger.d("productId  = $productId");
      context.pushNamed("${Routes.products}/$productId");
    } catch (error, stackTrace) {
      logger.e(
        "Could not parse the productId",
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void _loadInitialPageIfReady(WebViewState state) {
    if (!state.isCookieReady || _hasLoadedInitialRequest) {
      return;
    }
    _hasLoadedInitialRequest = true;
    _controller.loadRequest(Uri.parse(AuthSessionService.hubspotBaseUrl));
  }

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        "FlutterPWAProductClicked",
        onMessageReceived: (JavaScriptMessage message) =>
            _onTapProduct(context, message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            // Update loading bar if required.
          },
          onPageStarted: (String url) {},
          onPageFinished: (String url) {},
          onHttpError: (HttpResponseError error) {},
          onWebResourceError: (WebResourceError error) {},
          onNavigationRequest: (NavigationRequest request) {
            // Prevent the embedded WebView from attempting to open the custom
            // app callback scheme directly.
            if (request.url.startsWith(
              "${AuthSessionService.callbackScheme}://",
            )) {
              logger.d(
                "Blocked custom callback scheme inside WebView: ${request.url}",
              );
              return NavigationDecision.prevent;
            }

            // Clear the persisted session if the user triggers HubSpot logout.
            if (request.url.contains("/_hcms/mem/logout")) {
              BlocProvider.of<WebViewCubit>(context).clearSession();
            }

            return NavigationDecision.navigate;
          },
        ),
      );

    final WebViewState currentState = BlocProvider.of<WebViewCubit>(
      context,
    ).state;
    _loadInitialPageIfReady(currentState);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WebViewCubit, WebViewState>(
      listener: (BuildContext context, WebViewState state) {
        _loadInitialPageIfReady(state);
      },
      builder: (BuildContext context, WebViewState state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text("Hello Web"),
            actions: [
              IconButton(
                tooltip: "Home",
                icon: const Icon(Icons.home),
                onPressed: () {
                  context.replace(Routes.home);
                },
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: state.isCookieReady
                    ? WebViewWidget(controller: _controller)
                    : const Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        );
      },
    );
  }
}
