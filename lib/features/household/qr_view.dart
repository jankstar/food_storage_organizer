import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// Draws a QR code, always dark on white, because many cameras cannot read an
/// inverted one.
class QrView extends StatefulWidget {
  const QrView({super.key, required this.data, required this.label});

  final String data;

  /// For VoiceOver.
  final String label;

  @override
  State<QrView> createState() => _QrViewState();
}

class _QrViewState extends State<QrView> {
  late QrImage _image = _create();

  QrImage _create() =>
      QrImage(QrCode(payload: QrPayload.fromString(widget.data)));

  @override
  void didUpdateWidget(QrView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) _image = _create();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: widget.label,
    child: AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(painter: QrPainter(_image)),
    ),
  );
}

@visibleForTesting
class QrPainter extends CustomPainter {
  const QrPainter(this.image);

  /// Width of the white border in modules, as the standard demands.
  static const border = 4;

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final module = size.shortestSide / (image.moduleCount + 2 * border);
    // One path without antialiasing leaves no gaps between the modules.
    final path = Path();
    for (var row = 0; row < image.moduleCount; row++) {
      for (var column = 0; column < image.moduleCount; column++) {
        if (!image.isDark(row, column)) continue;
        path.addRect(
          Rect.fromLTWH(
            (column + border) * module,
            (row + border) * module,
            module,
            module,
          ),
        );
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(QrPainter oldDelegate) => oldDelegate.image != image;
}
