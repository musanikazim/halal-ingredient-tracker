import 'dart:math' as math;

import 'catalog.dart';
import 'parser.dart';

/// One line of text and its four corners in the photo, in pixels: top left,
/// top right, bottom right, bottom left.
class TextLine {
  const TextLine(this.text, this.corners);

  final String text;
  final List<math.Point<double>> corners;

  math.Point<double> get centre => math.Point(
    corners.fold(0.0, (sum, p) => sum + p.x) / corners.length,
    corners.fold(0.0, (sum, p) => sum + p.y) / corners.length,
  );
}

/// Everything read in one photo.
class PhotoText {
  const PhotoText({
    required this.width,
    required this.height,
    required this.lines,
  });

  final double width;
  final double height;
  final List<TextLine> lines;
}

enum AreaKind {
  /// Found under an "Ingredients" heading.
  heading,

  /// No heading. This is where known ingredients are.
  guess,

  /// Only a nutrition table is visible.
  nutrition,

  /// No text at all.
  empty,
}

/// The part of a photo that holds the ingredient list.
class LabelArea {
  const LabelArea(this.kind, this.bounds, this.text, {this.known = 0});

  final AreaKind kind;
  final math.Rectangle<double> bounds;

  /// Text of the list, one printed line per line.
  final String text;

  /// How many names in it the database has.
  final int known;
}

/// Finds the ingredient list among everything else that is printed on a pack.
///
/// The order in which text recognition returns lines says nothing about where
/// they stand, so everything here works from positions.
class LabelLayout {
  const LabelLayout(this.catalog);

  final IngredientCatalog catalog;

  /// Picks the reading of a photo in which most ingredients can be recognised.
  (PhotoText, LabelArea) best(List<PhotoText> readings) => readings
      .map((r) => (r, find(r)))
      .reduce((a, b) => b.$2.known > a.$2.known ? b : a);

  LabelArea find(PhotoText photo) {
    final lines = _straighten(photo.lines);
    if (lines.isEmpty) {
      return LabelArea(
        AreaKind.empty,
        math.Rectangle(0, 0, photo.width, photo.height),
        '',
      );
    }

    final parser = IngredientParser(catalog, scanned: true);
    List<_Line>? best;
    var bestScore = 0.0;
    var known = 0;
    for (final line in lines) {
      if (!IngredientParser.isHeading(line.text)) continue;
      final list = _below(line, lines);
      final names = parser.parse(_join(list)).ingredients;
      final listed = _known(names);
      // Labels repeat the list in several languages. The one with the most
      // names from the database is the English one.
      final score = listed + (names.isEmpty ? 0.0 : 0.5);
      if (score > bestScore) {
        bestScore = score;
        best = list;
        known = listed;
      }
    }
    if (best != null) {
      return LabelArea(
        AreaKind.heading,
        _bounds(best, photo),
        _join(best),
        known: known,
      );
    }

    final hits = [
      for (final line in lines)
        if (_namesIngredient(line.text)) line,
    ];
    if (_isNutrition(lines, hits)) {
      return LabelArea(AreaKind.nutrition, _bounds(lines, photo), '');
    }
    final bounds = _bounds(hits.length < 2 ? lines : hits, photo);
    final text = read(photo, bounds);
    return LabelArea(
      AreaKind.guess,
      bounds,
      text,
      known: _known(parser.parse(text).ingredients),
    );
  }

  int _known(List<String> names) =>
      names.where((n) => catalog.lookup(n) != null).length;

  /// All text whose centre lies inside [area], in reading order.
  String read(PhotoText photo, math.Rectangle<double> area) {
    final inside = [
      for (final line in photo.lines)
        if (area.containsPoint(line.centre)) line,
    ];
    final columns = <List<_Line>>[];
    for (final line in _straighten(inside)) {
      final touching = [
        for (final c in columns)
          if (c.any((l) => l.sharesColumn(line))) c,
      ];
      columns.removeWhere(touching.contains);
      columns.add([for (final c in touching) ...c, line]);
    }
    double left(List<_Line> c) => c.map((l) => l.left).reduce(math.min);
    columns.sort((a, b) => left(a).compareTo(left(b)));
    return columns.map(_join).join('\n');
  }

  /// The heading and the lines under it that belong to the same list.
  static List<_Line> _below(_Line heading, List<_Line> all) {
    final list = [heading];
    final lines = all.where((l) => l.y > heading.y - heading.height / 3);
    var left = heading.left;
    var right = heading.right;
    var last = heading;
    // Height and distance of the lines of the list, known after the first.
    double? height = IngredientParser.hasTextAfterHeading(heading.text)
        ? heading.height
        : null;
    double? pitch;

    for (final line in lines) {
      if (identical(line, heading)) continue;
      final step = line.y - last.y;
      if (step.abs() < 0.5 * math.min(line.height, last.height)) {
        // The same printed line, read in two parts.
        final gap = math.max(line.left - last.right, last.left - line.right);
        if (gap > -line.height && gap < 1.5 * line.height) {
          list.add(line);
          left = math.min(left, line.left);
          right = math.max(right, line.right);
          if (line.left > last.left) last = line;
        }
        continue;
      }
      final overlap = math.min(right, line.right) - math.max(left, line.left);
      if (overlap < 0.5 * math.min(right - left, line.width)) continue;
      if (IngredientParser.isHeading(line.text)) break;
      if (IngredientParser.startsAfterList(line.text)) break;

      if (height == null) {
        final large = math.max(heading.height, line.height);
        if (step > 5 * large) break;
        if (_continuesTitle(heading, last, line, lines)) {
          last = line;
          continue;
        }
        height = line.height;
      } else {
        if (line.height > 1.7 * height) break;
        if (line.height < 0.5 * height) continue;
        final limit = pitch == null
            ? 3.5 * height
            : math.max(2.2 * height, 1.7 * pitch);
        if (step > limit) break;
        pitch = pitch == null ? step : (pitch + step) / 2;
        height = (3 * height + line.height) / 4;
      }
      list.add(line);
      left = math.min(left, line.left);
      right = math.max(right, line.right);
      last = line;
    }
    return list;
  }

  /// "Ingredients of Tandoori Chicken" may wrap onto a second line. That line
  /// is as large as the title, and what follows is clearly smaller.
  static bool _continuesTitle(
    _Line heading,
    _Line last,
    _Line line,
    Iterable<_Line> lines,
  ) {
    if (!IngredientParser.isTitle(heading.text)) return false;
    if (line.height < 0.6 * heading.height) return false;
    if (line.y - last.y > 2 * heading.height) return false;
    final next = lines.where(
      (l) => l.y > line.y + line.height / 2 && l.sharesColumn(line),
    );
    return next.isNotEmpty && next.first.height < 0.75 * line.height;
  }

  bool _namesIngredient(String text) => IngredientParser(
    catalog,
  ).parse(text).ingredients.any((n) => catalog.lookup(n) != null);

  static final _nutritionWord = RegExp(
    r'\b(?:nutrition(?:al)?|serving|calories|energy|kcal|kj|total fat|'
    r'saturate[sd]|trans fat|cholest\w*|sodium|carbohydrates?|fib(?:er|re)|'
    r'sugars|protein|daily values?|vitamin)\b',
    caseSensitive: false,
  );

  static bool _isNutrition(List<_Line> lines, List<_Line> hits) {
    bool nutrition(_Line l) => _nutritionWord.hasMatch(l.text);
    final words = {
      for (final l in lines)
        for (final m in _nutritionWord.allMatches(l.text)) m[0]!.toLowerCase(),
    };
    return words.length >= 4 && hits.where((l) => !nutrition(l)).length < 4;
  }

  /// Turns the photo so that the text runs straight, then sorts top to bottom.
  static List<_Line> _straighten(List<TextLine> lines) {
    final usable = [
      for (final l in lines)
        if (l.corners.length == 4 && l.text.trim().isNotEmpty) l,
    ];
    if (usable.isEmpty) return const [];
    double length(TextLine l) => l.corners[0].distanceTo(l.corners[1]);
    // Long lines give the angle best.
    final long = [...usable]..sort((a, b) => length(b).compareTo(length(a)));
    final angles = [
      for (final l in long.take(math.max(1, long.length ~/ 2)))
        math.atan2(
          l.corners[1].y - l.corners[0].y,
          l.corners[1].x - l.corners[0].x,
        ),
    ]..sort();
    final angle = angles[angles.length ~/ 2];
    return [for (final l in usable) _Line(l, angle)]
      ..sort((a, b) => a.y.compareTo(b.y));
  }

  static String _join(List<_Line> lines) {
    final rows = <List<_Line>>[];
    for (final line in [...lines]..sort((a, b) => a.y.compareTo(b.y))) {
      final row = rows.isEmpty ? null : rows.last;
      if (row != null &&
          line.y - row.last.y < 0.5 * math.min(line.height, row.last.height)) {
        row.add(line);
      } else {
        rows.add([line]);
      }
    }
    return [
      for (final row in rows)
        (row..sort((a, b) => a.left.compareTo(b.left)))
            .map((l) => l.text)
            .join(' '),
    ].join('\n');
  }

  static math.Rectangle<double> _bounds(List<_Line> lines, PhotoText photo) {
    final points = [for (final l in lines) ...l.source.corners];
    final margin =
        lines.map((l) => l.height).reduce((a, b) => a + b) / lines.length / 2;
    double low(Iterable<double> v) => math.max(0, v.reduce(math.min) - margin);
    return math.Rectangle.fromPoints(
      math.Point(low(points.map((p) => p.x)), low(points.map((p) => p.y))),
      math.Point(
        math.min(photo.width, points.map((p) => p.x).reduce(math.max) + margin),
        math.min(
          photo.height,
          points.map((p) => p.y).reduce(math.max) + margin,
        ),
      ),
    );
  }
}

/// A line in straightened coordinates.
class _Line {
  factory _Line(TextLine source, double angle) {
    final c = math.cos(-angle);
    final s = math.sin(-angle);
    final p = [
      for (final q in source.corners)
        math.Point(q.x * c - q.y * s, q.x * s + q.y * c),
    ];
    return _Line._(
      source,
      math.min(p[0].x, p[3].x),
      math.max(p[1].x, p[2].x),
      (p[0].y + p[1].y + p[2].y + p[3].y) / 4,
      (p[0].distanceTo(p[3]) + p[1].distanceTo(p[2])) / 2,
    );
  }

  _Line._(this.source, this.left, this.right, this.y, this.height);

  final TextLine source;
  final double left;
  final double right;

  /// Vertical centre.
  final double y;
  final double height;

  String get text => source.text;
  double get width => right - left;

  bool sharesColumn(_Line other) =>
      math.min(right, other.right) - math.max(left, other.left) >
      0.5 * math.min(width, other.width);
}
