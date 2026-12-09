import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutterpwa/app_module.dart';
import 'package:flutterpwa/features/home/home_cubit.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _onTapLoginSSO(BuildContext context) async {
    final HomeCubit cubit = BlocProvider.of<HomeCubit>(context);
    final bool isAuthenticated = await cubit.loginWithSso();
    if (isAuthenticated && context.mounted) {
      context.replace(Routes.webView);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HomeCubit, HomeState>(
      listener: (BuildContext context, HomeState state) {
        final String? errorMessage = state.errorMessage;
        if (state.status == FetchStatus.failure &&
            errorMessage != null &&
            errorMessage.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage)),
          );
        }
      },
      builder: (BuildContext context, HomeState state) {
        final bool isSubmitting = state.status == FetchStatus.submitting;
        final bool isLoggedIn = state.isLoggedIn ?? false;

        return Scaffold(
          appBar: AppBar(title: const Text("Hello  Home")),
          body: Column(
            spacing: 24,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () => _onTapLoginSSO(context),
                    child: Text(isSubmitting ? "Signing In..." : "Login SSO"),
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
                    child: const Text("Go To Web"),
                  ),
                ],
              ),
              if (isLoggedIn)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () {
                        BlocProvider.of<HomeCubit>(context).logout();
                      },
                      child: const Text("Clear Stored Session"),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
