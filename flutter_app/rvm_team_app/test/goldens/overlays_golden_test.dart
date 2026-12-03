// team_app #156, build plan step 11: the overlays, which the kit does not
// draw ("needs design"; built from the tokens): the sheet header, dialogs
// with their actions in kit buttons, a toast above an open sheet, and a
// dialog opened over a screen, in the #156 matrix (320 px, text x1 and x3,
// light and dark). Sample words are the app's real ones.
//
// The dialogs are drawn over the barrier showDialog puts behind them
// (Flutter's black54 here; the theme sets none), so the images show how
// well a dialog stands off its scrim. In dark mode it barely does: the
// dialog is bg #121110 and the scrim over a dark page is about #080807,
// near 1.06:1, and the shadow does not show on dark. That is a question for
// the designer (build plan section 10), not a colour picked here.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/app_feedback.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'golden_matrix.dart';

void main() {
  goldenMatrix('overlays', (context) {
    // The barrier a dialog opened with showDialog sits on (dialog.dart:
    // barrierColor ?? the dialog theme's ?? black54).
    final barrier = DialogTheme.of(context).barrierColor ?? Colors.black54;
    Widget dialog(
            {required String title,
            required String body,
            required String confirm,
            bool destructive = false}) =>
        Stack(
          children: [
            Positioned.fill(
              child: ModalBarrier(color: barrier, dismissible: false),
            ),
            Padding(
              padding: const EdgeInsets.all(RvmSpacing.md),
              child: AlertDialog(
                insetPadding: EdgeInsets.zero,
                title: Text(title),
                content: Text(body),
                actions: [
                  TeamDialogActions(
                    confirmLabel: confirm,
                    destructive: destructive,
                    onConfirm: () {},
                    onCancel: () {},
                  ),
                ],
              ),
            ),
          ],
        );

    return [
      caption(context, 'sheet header (TeamSheetHeader)'),
      TeamSheetHeader(
        title: 'Send feedback',
        icon: Icons.feedback_outlined,
        onClose: () {},
      ),
      caption(context, 'dialog over its barrier: dark confirm'),
      dialog(
          title: 'Edit post',
          body: 'Change what your post says.',
          confirm: 'Save'),
      caption(context, 'dialog over its barrier: destructive confirm'),
      dialog(
          title: 'Delete this post?',
          body: 'This cannot be undone.',
          confirm: 'Delete',
          destructive: true),
    ];
  });

  // A dialog opened with showTeamDialog over a screen, on a 320 x 568
  // phone: the real route, its barrier over the page, and the dialog's
  // edge against it.
  for (final dark in [false, true]) {
    for (final scale in [1.0, 3.0]) {
      final theme = dark ? 'dark' : 'light';
      testWidgets('dialog over a screen, $theme, text x${scale.round()}',
          (tester) async {
        debugDisableShadows = false;
        try {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? RvmTheme.dark() : RvmTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                appBar: AppBar(title: const Text('Wall')),
                body: ListView(
                  padding: const EdgeInsets.all(RvmSpacing.md),
                  children: [
                    const TeamCard(
                      child: Text('Change what your post says.'),
                    ),
                    const SizedBox(height: RvmSpacing.md),
                    TextButton(
                      onPressed: () => showTeamDialog<void>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                          title: const Text('Delete this post?'),
                          content: const Text('This cannot be undone.'),
                          actions: [
                            TeamDialogActions(
                              confirmLabel: 'Delete',
                              destructive: true,
                              onConfirm: () => Navigator.of(dialog).pop(),
                            ),
                          ],
                        ),
                      ),
                      child: const Text('Open'),
                    ),
                  ],
                ),
              ),
            ),
          ));
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                  'images/dialog_screen_${theme}_x${scale.round()}.png'));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }

  // A toast above an open sheet, on a 320 x 568 phone. One real message
  // per image: the same message twice inside two seconds is collapsed.
  const messages = [
    'Thank you. Your feedback was sent.',
    'Absent reason saved.',
    'Task updated.',
    'Password changed.',
  ];
  var next = 0;
  for (final dark in [false, true]) {
    for (final scale in [1.0, 3.0]) {
      final theme = dark ? 'dark' : 'light';
      final message = messages[next++];
      testWidgets('toast over a sheet, $theme, text x${scale.round()}',
          (tester) async {
        debugDisableShadows = false;
        try {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(MaterialApp(
            navigatorKey: rootNavigatorKey,
            debugShowCheckedModeBanner: false,
            theme: dark ? RvmTheme.dark() : RvmTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                appBar: AppBar(title: const Text('Requests')),
                body: Center(
                  child: TextButton(
                    onPressed: () => showTeamSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (sheet) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                            RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.s5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TeamSheetHeader(
                              title: 'Raise a request',
                              icon: Icons.edit_note_rounded,
                              onClose: () => Navigator.of(sheet).pop(),
                            ),
                            const SizedBox(height: RvmSpacing.md),
                            const TextField(
                              minLines: 3,
                              maxLines: 3,
                              decoration: InputDecoration(
                                  labelText: 'Please describe your request'),
                            ),
                            const SizedBox(height: RvmSpacing.md),
                            TeamPrimaryButton(
                                label: 'Submit', onPressed: () {}),
                          ],
                        ),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ));
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          showAppMessage(message);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                  'images/toast_sheet_${theme}_x${scale.round()}.png'));
          // Let the toast run out before the test ends.
          await tester.pump(const Duration(seconds: 5));
          await tester.pump(const Duration(milliseconds: 300));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
