// team_app #156 review: the floating tab bar in the app's real fonts with
// the real role tab sets (teamTabsFor) on 320, 360 and 390 px phones, at
// text x1 and x3. Before the review the CEO's eight tabs had 6.4 px labels
// and 37 px tabs at 320, 8.4 px and 45.8 px at 390, and the faculty's
// "Attendance" 7.2 px at 320. Now:
//
// - the labels are drawn at one size, never below 10 px (the old bar drew
//   9.5), never above 11 px times the text size's first 1.3;
// - every tab is a 48 px target where the phone can give every tab that;
//   where it cannot (eight tabs under 384 px), the bar takes the whole
//   width and the tabs are equal, but for a label whose word needs more;
// - a label wraps only between its words, never inside one, and stays
//   inside its tab.

import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/auth/team_permissions.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/features/shell/tab_registry.dart';
import 'package:rvm_team_app/router/module_routes.dart';
import 'package:rvm_team_app/widgets/team_tab_bar.dart';

const _caps = EssCapabilities(
  tabs: ['home', 'inbox', 'wall', 'team', 'me'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: false,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: false,
  approvalRequestTypes: [],
  hrScope: [],
  wallPost: true,
  wallAnnounce: false,
  wallModerate: false,
  pushEnabled: true,
  integrityRequired: false,
);

/// `/crm/module` open, ready without a round trip: the tab sets are built
/// before any test body runs.
class _FixedCrmBloc extends CrmModuleBloc {
  _FixedCrmBloc()
      : super(() async => const CrmModule(
              enabled: false,
              level: null,
              winbackVisible: false,
              winbackCanManage: false,
              tabs: [],
              defaultTab: null));

  @override
  CrmModuleState get state => const CrmModuleState(
        status: CrmModuleStatus.ready,
        module: CrmModule(
          enabled: true,
          level: 'counsellor',
          winbackVisible: false,
          winbackCanManage: false,
          tabs: [],
          defaultTab: null,
        ),
      );
}

/// The tabs [role] sees, as the shell builds them.
List<TeamTabItem> _tabsOf(AppRole role, {Set<TeamModule> modules = const {}}) =>
    [
      for (final tab
          in teamTabsFor(TeamViewer(role: role, caps: _caps, modules: modules)))
        TeamTabItem(
            label: tab.label, icon: tab.icon, selectedIcon: tab.selectedIcon),
    ];

/// The lines [label]'s text was laid out in.
List<String> _lines(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(find
      .descendant(of: find.text(label), matching: find.byType(RichText))
      .first);
  final lines = <String>[];
  double? top;
  for (var i = 0; i < label.length; i++) {
    final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1));
    if (boxes.isEmpty) continue;
    if (top == null || boxes.first.top > top + 1) {
      lines.add('');
      top = boxes.first.top;
    }
    lines.last += label[i];
  }
  return [for (final line in lines) line.trim()];
}

void main() {
  getIt.registerSingleton<CrmModuleBloc>(_FixedCrmBloc());
  final sets = {
    // The Scheduler lists the CRM for these sign-ins (#161).
    'CEO': _tabsOf(AppRole.ceo, modules: {TeamModule.crm}),
    'faculty': _tabsOf(AppRole.faculty),
    'faculty with Social': _tabsOf(AppRole.faculty, modules: {
      TeamModule.social,
    }),
    'sales': _tabsOf(AppRole.salesExecutive, modules: {TeamModule.crm}),
  };

  test('the sets are the real ones', () {
    // The CEO gets no Inbox: nobody can assign a priority task to the CEO.
    expect([
      for (final t in sets['CEO']!) t.label
    ], [
      'Home',
      'CRM',
      'Tasks',
      'Wall',
      'My Team',
      'Me',
    ]);
    expect([for (final t in sets['faculty']!) t.label],
        ['Home', 'Attendance', 'Tasks', 'Wall', 'My Team', 'Me']);
    expect(sets['faculty with Social']!, hasLength(7));
  });

  for (final MapEntry(key: who, value: tabs) in sets.entries) {
    for (final width in [320.0, 360.0, 390.0]) {
      for (final scale in [1.0, 3.0]) {
        testWidgets('$who, ${tabs.length} tabs, $width px, text x$scale',
            (tester) async {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(MaterialApp(
            theme: RvmTheme.light(),
            home: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar:
                  TeamTabBar(items: tabs, selectedIndex: 1, onSelected: (_) {}),
            ),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // One size, never below the floor.
          final sizes = {
            for (final t in tabs)
              tester.widget<Text>(find.text(t.label)).style!.fontSize!,
          };
          expect(sizes, hasLength(1));
          expect(
              sizes.single, greaterThanOrEqualTo(TeamTabBar.minLabelFontSize));
          expect(
              sizes.single,
              lessThanOrEqualTo(TeamTabBar.labelFontSize *
                      math.min(scale, TeamTabBar.maxLabelTextScale) +
                  0.001));

          Rect tab(String label) => tester.getRect(find
              .ancestor(
                  of: find.text(label), matching: find.byType(GestureDetector))
              .first);
          final widths = [for (final t in tabs) tab(t.label).width];
          if (tabs.length * TeamTabBar.minTabWidth <= width) {
            // Every tab a 48 px target.
            for (var i = 0; i < tabs.length; i++) {
              expect(widths[i], greaterThanOrEqualTo(TeamTabBar.minTabWidth),
                  reason: tabs[i].label);
            }
          } else {
            // Too narrow for that: the whole width, the tabs equal but for
            // a label whose word needs more ("Attendance").
            final bar = tester.getRect(find
                .descendant(
                    of: find.byType(TeamTabBar),
                    matching: find.byType(DecoratedBox))
                .first);
            expect(bar.left, 0);
            expect(bar.right, width);
            final narrow = widths.reduce(math.min);
            final equal = [
              for (var i = 0; i < tabs.length; i++)
                if (widths[i] < narrow + 0.01) tabs[i].label,
            ];
            expect(equal.length, greaterThanOrEqualTo(tabs.length - 1));
            // Never narrower than the old full-width bar's eight tabs.
            expect(narrow, greaterThanOrEqualTo(width / 8 - 0.01));
          }

          for (final t in tabs) {
            final label = tester.getRect(find.text(t.label));
            final own = tab(t.label);
            expect(label.left, greaterThanOrEqualTo(own.left), reason: t.label);
            expect(label.right, lessThanOrEqualTo(own.right), reason: t.label);
            // Whole words on every line, one or two lines.
            final words = t.label.split(' ');
            final lines = _lines(tester, t.label);
            expect(lines.length, inInclusiveRange(1, 2), reason: t.label);
            for (final line in lines) {
              expect(line.split(' ').every(words.contains), isTrue,
                  reason: '${t.label} broke into "$line"');
            }
          }
        });
      }
    }
  }

  testWidgets('the CEO at 390 px: one line, 48 px tabs, the kit height',
      (tester) async {
    final tabs = sets['CEO']!;
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: Scaffold(
        body: const SizedBox.expand(),
        bottomNavigationBar:
            TeamTabBar(items: tabs, selectedIndex: 0, onSelected: (_) {}),
      ),
    ));
    await tester.pumpAndSettle();
    for (final t in tabs) {
      expect(_lines(tester, t.label), [t.label]);
    }
    expect(
        tester
            .getSize(find
                .descendant(
                    of: find.byType(TeamTabBar),
                    matching: find.byType(DecoratedBox))
                .first)
            .height,
        RvmSize.tabBar);
  });
}
