import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/layout.dart';
import '../core/parser.dart';
import '../l10n/strings.dart';
import 'camera_screen.dart';
import 'ingredient_card.dart';
import 'review_screen.dart';
import 'services.dart';

/// Shows the photo with a box around the ingredient list the app found. The
/// user confirms it or moves it. Nothing outside the box is read.
class AreaScreen extends StatefulWidget {
  const AreaScreen({
    super.key,
    required this.services,
    required this.picture,
    required this.photo,
    required this.area,
  });

  final Services services;
  final Uint8List picture;
  final PhotoText photo;
  final LabelArea area;

  @override
  State<AreaScreen> createState() => _AreaScreenState();
}

class _AreaScreenState extends State<AreaScreen> {
  /// The box, in pixels of the photo.
  late Rect _box = Rect.fromLTRB(
    widget.area.bounds.left,
    widget.area.bounds.top,
    widget.area.bounds.right,
    widget.area.bounds.bottom,
  );
  bool _moved = false;

  /// Which corner is held: -1 or 1 for each direction. Null moves the box.
  (int, int)? _corner;

  void _hold(Offset at, double scale) {
    final reach = 36 / scale;
    _corner = null;
    for (final (x, y) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      final corner = Offset(
        x < 0 ? _box.left : _box.right,
        y < 0 ? _box.top : _box.bottom,
      );
      if ((corner - at).distance < reach) _corner = (x, y);
    }
  }

  void _drag(Offset by, double scale) {
    final width = widget.photo.width;
    final height = widget.photo.height;
    final least = 48 / scale;
    var Rect(:left, :top, :right, :bottom) = _box;
    if (_corner case (final x, final y)) {
      if (x < 0) left = (left + by.dx).clamp(0, math.max(0, right - least));
      if (x > 0) {
        right = (right + by.dx).clamp(math.min(width, left + least), width);
      }
      if (y < 0) top = (top + by.dy).clamp(0, math.max(0, bottom - least));
      if (y > 0) {
        bottom = (bottom + by.dy).clamp(math.min(height, top + least), height);
      }
    } else {
      final dx = by.dx.clamp(-left, width - right);
      final dy = by.dy.clamp(-top, height - bottom);
      left += dx;
      right += dx;
      top += dy;
      bottom += dy;
    }
    setState(() {
      _box = Rect.fromLTRB(left, top, right, bottom);
      _moved = true;
    });
  }

  void _read() {
    final catalog = widget.services.catalog;
    final text = !_moved && widget.area.text.isNotEmpty
        ? widget.area.text
        : LabelLayout(catalog).read(
            widget.photo,
            math.Rectangle(_box.left, _box.top, _box.width, _box.height),
          );
    final label = IngredientParser(catalog, scanned: true).parse(text);
    if (label.ingredients.isEmpty) {
      showNote(context, const Strings().noText);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(
          services: widget.services,
          label: label,
          sourceText: text,
          scanned: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const strings = Strings();
    final photo = widget.photo;
    return Scaffold(
      appBar: AppBar(title: Text(strings.areaTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(switch (widget.area.kind) {
                AreaKind.heading => strings.areaFound,
                AreaKind.nutrition => strings.areaNutrition,
                _ => strings.areaGuess,
              }),
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: photo.width / photo.height,
                  child: LayoutBuilder(
                    builder: (context, space) {
                      final scale = space.maxWidth / photo.width;
                      return GestureDetector(
                        onPanDown: (d) => _hold(d.localPosition / scale, scale),
                        onPanUpdate: (d) => _drag(d.delta / scale, scale),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(
                              widget.picture,
                              fit: BoxFit.fill,
                              cacheWidth: 1440,
                              errorBuilder: (_, _, _) => const SizedBox(),
                            ),
                            CustomPaint(
                              painter: _BoxPainter(
                                Rect.fromLTRB(
                                  _box.left * scale,
                                  _box.top * scale,
                                  _box.right * scale,
                                  _box.bottom * scale,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(onPressed: _read, child: Text(strings.readArea)),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => CameraScreen(services: widget.services),
                      ),
                    ),
                    child: Text(strings.retake),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Darkens the photo outside the box and marks its corners.
class _BoxPainter extends CustomPainter {
  const _BoxPainter(this.box);

  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRect(box),
        Paint()..color = const Color(0x99000000),
      )
      ..drawRect(
        box,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    for (final corner in [
      box.topLeft,
      box.topRight,
      box.bottomLeft,
      box.bottomRight,
    ]) {
      canvas
        ..drawCircle(corner, 11, Paint()..color = Colors.white)
        ..drawCircle(corner, 8, Paint()..color = const Color(0xFF14695A));
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.box != box;
}
