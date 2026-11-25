// team_app #156, build plan step 11: the overlays, which the kit does not
// draw ("needs design"; built from the tokens): the sheet header, dialogs
// with their actions in kit buttons, and a toast above an open sheet, in
// the #156 matrix (320 px, text x1 and x3, light and dark). Sample words
// are the app's real ones.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/app_feedback.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'golden_matrix.dart';

void main() {
  goldenMatrix('overlays', (context) {
    Widget dialog(
            {required String title,
            required String body,
            required String confirm,
            bool destructive = false}) =>
        AlertDialog(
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
        );

    return [
      caption(context, 'sheet header (TeamSheetHeader)'),
      TeamSheetHeader(
        title: 'Send feedback',
        icon: Icons.feedback_outlined,
        onClose: () {},
      ),
      caption(context, 'dialog: dark confirm (TeamDialogActions)'),
      dialog(
          title: 'Edit post',
          body: 'Change what your post says.',
          confirm: 'Save'),
      caption(context, 'dialog: destructive confirm'),
      dialog(
          title: 'Delete this post?',
          body: 'This cannot be undone.',
          confirm: 'Delete',
          destructive: true),
    ];
  });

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
