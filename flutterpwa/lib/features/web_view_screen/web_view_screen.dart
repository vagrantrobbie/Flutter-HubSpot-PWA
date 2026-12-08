import 'package:flutterpwa/app_module.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:convert';

import 'package:webview_flutter/webview_flutter.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;

  void _onTapProduct(BuildContext context, JavaScriptMessage message) {
    logger.d("On Button Pressed");
    logger.d(message);
    logger.d(jsonDecode(message.message));
    try {
      final productId = jsonDecode(message.message)["id"];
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
            // Update loading bar.
          },
          onPageStarted: (String url) {},
          onPageFinished: (String url) {},
          onHttpError: (HttpResponseError error) {},
          onWebResourceError: (WebResourceError error) {},
          // onNavigationRequest: (NavigationRequest request) {
          //   if (request.url.startsWith('https://www.youtube.com/')) {
          //     return NavigationDecision.prevent;
          //   }
          //   return NavigationDecision.navigate;
          // },
        ),
      )
      ..loadRequest(Uri.parse("https://hubspot.vagrant.nz/"));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Hello Web")),
      body: Column(
        children: [
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
