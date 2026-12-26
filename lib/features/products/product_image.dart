import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/category.dart';
import '../../core/category_style.dart';

/// Picture of a product, or the symbol of its category (B-31).
class ProductImage extends StatefulWidget {
  const ProductImage({
    super.key,
    required this.url,
    required this.category,
    this.size = 40,
  });

  final String? url;

  /// Code, possibly unknown to this version.
  final String? category;
  final double size;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  File? _file;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_file == null) unawaited(_load());
  }

  @override
  void didUpdateWidget(ProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.url == oldWidget.url) return;
    _file = null;
    unawaited(_load());
  }

  Future<void> _load() async {
    final url = widget.url;
    if (url == null) return;
    final scope = AppServicesScope.of(context);
    final file = await scope.services.images.load(
      url,
      mayLoad: scope.mayLoadImages,
    );
    if (file == null || !mounted || url != widget.url) return;
    setState(() => _file = file);
  }

  @override
  Widget build(BuildContext context) {
    final group = ProductCategory.tryParse(widget.category)?.group;
    final symbol = Icon(
      group?.icon ?? Icons.label_outline,
      size: widget.size * 0.6,
      color: group?.color(Theme.of(context).brightness),
    );
    final file = _file;
    // The name stands next to it.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: file == null
            ? Center(child: symbol)
            : ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.file(
                  file,
                  fit: BoxFit.contain,
                  // Pictures are up to 5 MB, but shown small.
                  cacheWidth:
                      (widget.size * MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                  errorBuilder: (_, _, _) => Center(child: symbol),
                ),
              ),
      ),
    );
  }
}
