// team_app #156, plan step 4: the type changed on every screen (Plus Jakarta
// Sans -> Inter and Outfit). Every other test draws text in the FlutterTest
// font, so none of them can see an overflow that only the real fonts cause.
// These checks draw the shared pieces screens are made of in the bundled
// fonts (flutter_test_config.dart in this folder) at the sizes #156 asks for:
// 320 x 568, text x3, keyboard open, light and dark.
//
// Known limit, not from the type change: a TeamPageHeader pinned above the
// list (Column[header, Expanded(list)]) does not fit 320 x 568 at text x3
// with the keyboard open. After the header pass (plan step 9, the kit's
// summary block) the header below is 449 px high at text x3 in these fonts
// (118 at x1), and the open keyboard leaves 268. The collapsing header now
// grows to fit its content; a pinned one is a per-screen decision (steps
// 14-30: scroll it with the content). Here the keyboard case scrolls the
// header with the content, so every piece is still measured.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';

double _width(String text, String family, {double size = 10}) {
  final painter = TextPainter(
    text: TextSpan(
        text: text, style: TextStyle(fontFamily: family, fontSize: size)),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The shared header as pushed screens use it (e.g. hr_bank_screen.dart):
/// back button (the route can pop), eyebrow, title, subtitle and an action.
Widget _header() => TeamPageHeader(
      title: 'Attendance correction',
      eyebrow: 'Requests',
      subtitle: const Text('Pick the day and say what went wrong'),
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded, tooltip: 'Refresh', onPressed: () {}),
      ],
    );

/// A heading, body text, a text field and the usual button rows, with the
/// rupee sign, punctuation and a Hindi line for the fallback font.
List<Widget> _content(TextTheme text) => [
      Text('Reason', style: text.titleLarge),
      const SizedBox(height: RvmSpacing.sm),
      Text('Pick one, then add a short note.', style: text.bodyMedium),
      const SizedBox(height: RvmSpacing.md),
      const TextField(
        decoration: InputDecoration(
          labelText: 'What went wrong',
          hintText: 'Forgot to punch out',
          helperText: 'Your manager sees this note',
        ),
      ),
      const SizedBox(height: RvmSpacing.md),
      SizedBox(
        width: double.infinity,
        child:
            FilledButton(onPressed: () {}, child: const Text('Send request')),
      ),
      const SizedBox(height: RvmSpacing.sm),
      Row(
        children: [
          Expanded(
            child:
                OutlinedButton(onPressed: () {}, child: const Text('Cancel')),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Expanded(
            child: FilledButton(onPressed: () {}, child: const Text('Approve')),
          ),
        ],
      ),
      TextButton(onPressed: () {}, child: const Text('View full log')),
      Text('₹1,200 · 12 Nov – 14 Nov', style: text.bodySmall),
      Text('हाज़िरी सुधार अनुरोध', style: text.bodyLarge),
      const SizedBox(key: ValueKey('end'), height: 1),
    ];

/// The app's pushed-screen layout: the header pinned above the list.
class _PinnedHeaderScreen extends StatelessWidget {
  const _PinnedHeaderScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            _header(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(RvmSpacing.md),
                children: _content(Theme.of(context).textTheme),
              ),
            ),
          ],
        ),
      );
}

/// The same pieces, the header scrolling with the content.
class _ScrollingHeaderScreen extends StatelessWidget {
  const _ScrollingHeaderScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListView(
          children: [
            _header(),
            Padding(
              padding: const EdgeInsets.all(RvmSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _content(Theme.of(context).textTheme),
              ),
            ),
          ],
        ),
      );
}

Future<void> _check(WidgetTester tester,
    {required ThemeData theme,
    required Widget screen,
    required double scale,
    required double keyboard}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  // '/' then '/probe', so the header shows its back button.
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    initialRoute: '/probe',
    routes: {'/': (_) => const SizedBox(), '/probe': (_) => screen},
  ));
  await tester.pump();
  expect(tester.takeException(), isNull);

  final context = tester.element(find.byWidget(screen));
  expect(MediaQuery.textScalerOf(context).scale(10), 10 * scale);
  expect(MediaQuery.viewInsetsOf(context).bottom, keyboard);
  expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
  expect(find.text('Attendance correction'), findsOneWidget);

  // Scroll through every row: each one lays out without an overflow.
  final list = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(find.byType(TextField), 120,
      scrollable: list);
  expect(tester.takeException(), isNull);
  await tester.scrollUntilVisible(find.byKey(const ValueKey('end')), 120,
      scrollable: list);
  expect(tester.takeException(), isNull);
  expect(find.text('हाज़िरी सुधार अनुरोध'), findsOneWidget);
}

void main() {
  test('this folder draws in the bundled fonts, not the FlutterTest font', () {
    // FlutterTest glyphs are one em wide: "Hello" at 10 px is 50 px there.
    for (final family in [
      RvmType.bodyFamily,
      RvmType.displayFamily,
      RvmType.monoFamily,
    ]) {
      expect(_width('Hello', family), lessThan(40), reason: family);
    }
    expect(_width('नमस्ते', RvmType.devanagariFamily),
        isNot(_width('नमस्ते', 'NoSuchFamily')));
  });

  for (final (name, theme) in [
    ('light', RvmTheme.light(seed: RvmColors.clay)),
    ('dark', RvmTheme.dark(seed: RvmColors.clay)),
  ]) {
    testWidgets('pinned header screen fits 320 x 568 at text x3, $name',
        (tester) async {
      await _check(tester,
          theme: theme,
          screen: const _PinnedHeaderScreen(),
          scale: 3,
          keyboard: 0);
    });

    testWidgets(
        'pinned header screen fits 320 x 568, keyboard open, text x1, $name',
        (tester) async {
      await _check(tester,
          theme: theme,
          screen: const _PinnedHeaderScreen(),
          scale: 1,
          keyboard: 300);
    });

    testWidgets(
        'header, field and buttons fit 320 x 568 at text x3 with the '
        'keyboard open, $name', (tester) async {
      await _check(tester,
          theme: theme,
          screen: const _ScrollingHeaderScreen(),
          scale: 3,
          keyboard: 300);
    });
  }
}
