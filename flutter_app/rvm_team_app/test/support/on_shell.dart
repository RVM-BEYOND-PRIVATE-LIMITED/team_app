import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG contrast ratio of two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// [color] composited on [background] (a translucent colour reads as what
/// it shows over).
Color over(Color color, Color background) =>
    Color.alphaBlend(color, background);

/// The colour a Text or Icon is drawn in: the style of the RichText it
/// paints (an Icon draws its glyph as a RichText too), with inherited
/// DefaultTextStyle and IconTheme already applied.
Color drawnColor(WidgetTester tester, Finder finder) {
  final rich = find.descendant(
      of: finder, matching: find.byType(RichText), matchRoot: true);
  final color = tester.widget<RichText>(rich.first).text.style?.color;
  expect(color, isNotNull, reason: '$finder draws no colour');
  return color!;
}

/// The fill of the nearest box above [finder] (a Container's colour or its
/// BoxDecoration's), so a band or a pill is read as drawn. The shell is
/// flat (rvm-ds@1): a gradient on the way fails.
Color fillAbove(WidgetTester tester, Finder finder) {
  for (final e in find
      .ancestor(of: finder, matching: find.byType(Container))
      .evaluate()) {
    final c = e.widget as Container;
    final d = c.decoration;
    if (d is BoxDecoration) {
      expect(d.gradient, isNull, reason: 'the shell is flat (rvm-ds@1)');
      if (d.color != null) return d.color!;
    }
    if (c.color != null) return c.color!;
  }
  throw StateError('no filled box above $finder');
}

/// Expects [finder] drawn in one of [roles] and reading on [background]
/// (composited there when translucent): [min] is 4.5 for words and 3 for
/// icons (WCAG 1.4.3 and 1.4.11).
void expectReads(WidgetTester tester, Finder finder,
    {required List<Color> roles,
    required Color background,
    required double min}) {
  final color = drawnColor(tester, finder);
  expect(roles.contains(color), isTrue,
      reason: '$finder is drawn in $color, not one of $roles');
  expect(
      contrast(over(color, background), background), greaterThanOrEqualTo(min),
      reason: '$finder: $color on $background');
}
