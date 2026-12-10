import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutterpwa/features/products/products_cubit.dart';
import 'package:flutterpwa/shared/base.dart';
import 'package:flutterpwa/shared/models/product_model.dart';
import 'package:material_ui/material_ui.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();

  ProductModel? _lastHydratedProduct;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  /// Synchronises form controllers when a fresh product record is loaded or
  /// returned from HubSpot after a save.
  void _hydrateControllersIfNeeded(ProductModel? product) {
    if (product == null || product == _lastHydratedProduct) {
      return;
    }
    _lastHydratedProduct = product;
    _nameController.text = product.name ?? "";
    _descriptionController.text = product.description ?? "";
    _priceController.text = product.price ?? "";
    _quantityController.text = product.quantity ?? "";
  }

  Future<void> _onSubmit(BuildContext context) async {
    final FormState? currentForm = _formKey.currentState;
    if (currentForm == null || !currentForm.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();
    final ProductsCubit cubit = BlocProvider.of<ProductsCubit>(context);
    await cubit.updateProduct(
      name: _nameController.text,
      description: _descriptionController.text,
      price: _priceController.text,
      quantity: _quantityController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductsCubit, ProductsState>(
      listener: (BuildContext context, ProductsState state) {
        _hydrateControllersIfNeeded(state.productModel);

        final String? errorMessage = state.errorMessage;
        if (state.status == FetchStatus.failure &&
            errorMessage != null &&
            errorMessage.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage)),
          );
        }

        final String? successMessage = state.saveSuccessMessage;
        if (state.status == FetchStatus.success &&
            successMessage != null &&
            successMessage.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(successMessage)),
          );
        }
      },
      builder: (BuildContext context, ProductsState state) {
        final ProductModel? productModel = state.productModel;
        _hydrateControllersIfNeeded(productModel);

        final String? hsImage = productModel?.hsImages;
        final bool hasImage = hsImage != null && hsImage.isNotEmpty;
        final bool isLoading =
            state.status == FetchStatus.loading && productModel == null;
        final bool isSubmitting = state.status == FetchStatus.submitting;

        return Scaffold(
          appBar: AppBar(
            title: Text(productModel?.name ?? "Product ${state.productId}"),
          ),
          body: isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 16,
                      children: <Widget>[
                        _AccessStatusCard(
                          isLoggedIn: state.isLoggedIn ?? false,
                          canWrite: state.canWrite,
                          contactLabel: state.contactLabel,
                          isOfflineError: state.isOfflineError,
                        ),
                        AspectRatio(
                          aspectRatio: 16 / 9,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              color: Colors.grey.withValues(alpha: 0.2),
                              child: hasImage
                                  ? CachedNetworkImage(
                                      imageUrl: hsImage,
                                      fit: BoxFit.fitHeight,
                                    )
                                  : const Center(
                                      child: Icon(
                                        Icons.inventory_2_outlined,
                                        size: 48,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        if (productModel?.hsSku != null &&
                            productModel!.hsSku!.isNotEmpty)
                          Text(
                            "SKU: ${productModel.hsSku}",
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        TextFormField(
                          controller: _nameController,
                          enabled: !isSubmitting,
                          decoration: const InputDecoration(
                            labelText: "Product Name",
                            border: OutlineInputBorder(),
                          ),
                          validator: (String? value) {
                            if (value == null || value.trim().isEmpty) {
                              return "Product name is required.";
                            }
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: _descriptionController,
                          enabled: !isSubmitting,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: "Description",
                            border: OutlineInputBorder(),
                          ),
                        ),
                        Row(
                          spacing: 16,
                          children: <Widget>[
                            Expanded(
                              child: TextFormField(
                                controller: _priceController,
                                enabled: !isSubmitting,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: "Price",
                                  prefixText: "\$",
                                  border: OutlineInputBorder(),
                                ),
                                validator: (String? value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return null;
                                  }
                                  if (double.tryParse(value.trim()) == null) {
                                    return "Enter a valid number.";
                                  }
                                  return null;
                                },
                              ),
                            ),
                            Expanded(
                              child: TextFormField(
                                controller: _quantityController,
                                enabled: !isSubmitting,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: "Quantity",
                                  border: OutlineInputBorder(),
                                ),
                                validator: (String? value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return null;
                                  }
                                  if (int.tryParse(value.trim()) == null) {
                                    return "Enter a whole number.";
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        FilledButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () => _onSubmit(context),
                          icon: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.cloud_upload_outlined),
                          label: Text(
                            isSubmitting
                                ? "Saving to HubSpot..."
                                : "Save Changes to HubSpot",
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _AccessStatusCard extends StatelessWidget {
  final bool isLoggedIn;
  final bool canWrite;
  final String? contactLabel;
  final bool isOfflineError;

  const _AccessStatusCard({
    required this.isLoggedIn,
    required this.canWrite,
    required this.contactLabel,
    required this.isOfflineError,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color backgroundColor = isOfflineError
        ? colors.errorContainer
        : (canWrite
              ? colors.primaryContainer
              : colors.surfaceContainerHighest);
    final Color foregroundColor = isOfflineError
        ? colors.onErrorContainer
        : (canWrite ? colors.onPrimaryContainer : colors.onSurfaceVariant);

    final IconData icon = isOfflineError
        ? Icons.wifi_off_outlined
        : (canWrite ? Icons.verified_user_outlined : Icons.lock_outline);

    final String titleText;
    if (isOfflineError) {
      titleText = "Connection unstable — changes not yet synced";
    } else if (!isLoggedIn) {
      titleText = "Not signed in via SSO";
    } else if (canWrite) {
      titleText = "Write access granted (${contactLabel ?? "Authenticated"})";
    } else {
      titleText = "Read-only contact (${contactLabel ?? "Authenticated"})";
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        spacing: 12,
        children: <Widget>[
          Icon(icon, color: foregroundColor),
          Expanded(
            child: Text(
              titleText,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: foregroundColor),
            ),
          ),
        ],
      ),
    );
  }
}
