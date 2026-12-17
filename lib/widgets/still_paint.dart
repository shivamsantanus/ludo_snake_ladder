import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A [CustomPaint] for a detailed picture that doesn't change: it is painted
/// once into an image, and every later frame just shows the image. A
/// `RepaintBoundary` alone saves only the recording; the phone would still
/// draw every stroke again on each frame that something over it moves.
///
/// The picture is painted directly until the image is ready (and for good, if
/// making one fails), so nothing ever flashes. A new image is made when the
/// painter says it [CustomPainter.shouldRepaint], or the size changes.
class StillPaint extends StatefulWidget {
  final CustomPainter painter;
  final Size size;

  /// How far outside [size] the painter draws, on every side.
  final double bleed;

  const StillPaint(
      {super.key, required this.painter, required this.size, this.bleed = 0});

  @override
  State<StillPaint> createState() => _StillPaintState();
}

class _StillPaintState extends State<StillPaint> {
  ui.Image? _image;
  double _ratio = 0;

  /// Counts the pictures asked for: an image that comes back late is dropped.
  int _asked = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    if (ratio != _ratio) {
      _ratio = ratio;
      _renew();
    }
  }

  @override
  void didUpdateWidget(covariant StillPaint old) {
    super.didUpdateWidget(old);
    if (widget.size != old.size ||
        widget.bleed != old.bleed ||
        widget.painter.runtimeType != old.painter.runtimeType ||
        widget.painter.shouldRepaint(old.painter)) {
      _renew();
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _renew() async {
    final asked = ++_asked;
    _image?.dispose();
    _image = null;
    final full = Size(widget.size.width + 2 * widget.bleed,
            widget.size.height + 2 * widget.bleed) *
        _ratio;
    if (widget.size.isEmpty || !full.isFinite) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(_ratio)
      ..translate(widget.bleed, widget.bleed);
    widget.painter.paint(canvas, widget.size);
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(full.width.ceil(), full.height.ceil());
    } catch (_) {
      // Keep painting it directly.
    } finally {
      picture.dispose();
    }
    if (image == null) return;
    if (!mounted || asked != _asked) {
      image.dispose();
      return;
    }
    setState(() => _image = image);
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return RepaintBoundary(
      child: CustomPaint(
        size: widget.size,
        painter: image == null
            ? widget.painter
            : _ImagePainter(image, _ratio, widget.bleed),
      ),
    );
  }
}

class _ImagePainter extends CustomPainter {
  final ui.Image image;
  final double ratio;
  final double bleed;
  _ImagePainter(this.image, this.ratio, this.bleed);

  @override
  void paint(Canvas canvas, Size size) {
    final px = Size(image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
      image,
      Offset.zero & px,
      Offset(-bleed, -bleed) & px / ratio,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_ImagePainter old) =>
      old.image != image || old.ratio != ratio || old.bleed != bleed;
}
