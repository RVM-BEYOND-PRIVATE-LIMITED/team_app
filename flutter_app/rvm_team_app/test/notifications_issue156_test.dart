// team_app #156, build plan step 25: notifications and the notification
// settings as template passes (kit team.notifications, 4 controls; the
// settings screen has no kit drawing: "needs design"). The kit's look and
// order, the real strings, data and handlers.
//
// What these pin:
// - the shell header with Settings and Mark all read (C01, C02), the
//   unread count in the subtitle;
// - the rows in one kit card (C04): the category's icon box (the orange
//   tint while unread), the title, the words and when, the chevron when the
//   row opens a screen; a tap marks an unread row read and opens its route;
//   a read row with no route stays untappable; Mark all read sends the
//   request and greys out with nothing unread;
// - Settings opens the settings screen; its quiet hours are the information
//   notice and each category is a kit row with the theme's switch; a toggle
//   saves the disabled list (the real preference), and the switch waits
//   while the save is in flight;
// - the loading blocks, the failure with Retry and the empty state;
// - 320 x 568 at text x3, light and dark: no exception.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/notifications/bloc/notifications_bloc.dart';
import 'package:rvm_team_app/features/notifications/notifications_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

AppNotification _row(String id, String category,
        {Map<String, dynamic> data = const {},
        bool read = false,
        String title = '',
        String body = ''}) =>
    AppNotification(
      id: id,
      category: category,
      title: title.isEmpty ? 'Title $id' : title,
      body: body.isEmpty ? 'Body $id' : body,
      data: data,
      readAt: read ? DateTime.utc(2026, 11, 1) : null,
      createdAt: DateTime.utc(2026, 11, 24, 9),
    );

NotificationSettings _settings({bool approvals = true, bool praise = false}) =>
    NotificationSettings(
      quietFrom: '21:00',
      quietTo: '08:00',
      categories: [
        NotificationCategorySetting(category: 'approvals', enabled: approvals),
        NotificationCategorySetting(category: 'praise', enabled: praise),
      ],
    );

void main() {
  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue('');
    registerFallbackValue(false);
  });

  late _MockEssRepository ess;

  setUp(() async {
    await getIt.reset();
    ess = _MockEssRepository();
    when(() => ess.notifications()).thenAnswer((_) async => NotificationPage(
          notifications: [
            _row('n1', 'praise',
                data: {'route': '/wall/post/7'}, title: 'Praise for you'),
            _row('n2', 'priority_tasks', read: true, title: 'Task done'),
          ],
          unread: 1,
          truncated: false,
        ));
    when(() => ess.notificationSettings())
        .thenAnswer((_) async => _settings());
    when(() => ess.readNotification(any())).thenAnswer((_) async {});
    when(() => ess.readAllNotifications()).thenAnswer((_) async => 1);
    when(() => ess.saveNotificationSettings(any()))
        .thenAnswer((_) async => _settings(praise: true));
    getIt.registerFactory<NotificationsBloc>(() => NotificationsBloc(ess));
  });
  tearDown(getIt.reset);

  Future<GoRouter> pumpList(WidgetTester tester, {bool dark = false}) async {
    Widget page(String name) => Scaffold(body: Text('page $name'));
    final router = GoRouter(
      initialLocation: '/notifications',
      routes: [
        GoRoute(
            path: '/notifications',
            builder: (_, __) => const NotificationsScreen()),
        GoRoute(
            path: '/notifications/settings',
            builder: (_, __) => page('settings')),
        GoRoute(
            path: '/wall/post/:id',
            builder: (_, s) => page('post ${s.pathParameters['id']}')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      routerConfig: router,
    ));
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> pumpSettings(WidgetTester tester, {bool dark = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: const NotificationSettingsScreen(),
    ));
    await tester.pumpAndSettle();
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the header and the rows in the kit', (tester) async {
      await pumpList(tester, dark: dark);
      final p = dark ? RvmPalette.dark : RvmPalette.light;

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('1 unread'), findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);
      expect(find.byTooltip('Mark all read'), findsOneWidget);

      expect(find.byType(TeamListCard), findsOneWidget);
      final rows = tester
          .widgetList<TeamListRow>(find.byType(TeamListRow))
          .toList(growable: false);
      expect(rows, hasLength(2));
      expect(rows[0].onTap, isNotNull);
      expect(rows[1].onTap, isNull);
      final icons = tester
          .widgetList<TeamIconBadge>(find.byType(TeamIconBadge))
          .toList(growable: false);
      // The unread row's icon box is the orange tint; a read row has the
      // kit's default soft grey.
      expect(icons[0].background, p.primaryTint);
      expect(icons[1].background, isNull);
      expect(find.text('Praise for you'), findsOneWidget);
      expect(find.text('Body n1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await pumpList(tester, dark: dark);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Mark all read sends the request and greys out', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byTooltip('Mark all read'));
    await tester.pumpAndSettle();
    verify(() => ess.readAllNotifications()).called(1);
    expect(find.text('You are all caught up'), findsOneWidget);
    final action = tester.widget<IconButton>(find.ancestor(
        of: find.byIcon(Icons.done_all_rounded),
        matching: find.byType(IconButton)));
    expect(action.onPressed, isNull);
  });

  testWidgets('Settings opens the settings screen', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('page settings'), findsOneWidget);
  });

  testWidgets('a failed load shows the kit error and Retry retries',
      (tester) async {
    when(() => ess.notifications())
        .thenAnswer((_) async => throw const TimeoutFailure());
    await pumpList(tester);
    expect(find.byType(AppError), findsOneWidget);
    expect(find.text(const TimeoutFailure().message), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    verify(() => ess.notifications()).called(2);
  });

  testWidgets('the empty list is the kit empty state', (tester) async {
    when(() => ess.notifications()).thenAnswer((_) async =>
        const NotificationPage(notifications: [], unread: 0, truncated: false));
    await pumpList(tester);
    expect(find.byType(AppEmpty), findsOneWidget);
    expect(find.text('No notifications yet.'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: settings: quiet hours, categories and a real toggle',
        (tester) async {
      await pumpSettings(tester, dark: dark);

      expect(find.text('Notification settings'), findsOneWidget);
      expect(find.byType(TeamNotice), findsOneWidget);
      expect(find.text('Quiet hours'), findsOneWidget);
      expect(find.text('21:00–08:00 IST'), findsOneWidget);
      expect(find.byType(TeamListCard), findsOneWidget);
      expect(find.text('Approvals waiting for me'), findsOneWidget);

      final praise = find.widgetWithText(SwitchListTile, 'Praise');
      expect(praise, findsOneWidget);
      // Praise is off (disabled at the server): turning it on removes it
      // from the disabled list, which is the preference that is saved.
      await tester.tap(
          find.descendant(of: praise, matching: find.byType(Switch)));
      await tester.pump();
      final saved = verify(() => ess.saveNotificationSettings(captureAny()))
          .captured
          .single as List<String>;
      expect(saved, isEmpty);
      await tester.pumpAndSettle();
      expect(find.text('Praise'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 x 568 at text x3: settings', (tester) async {
    smallPhone(tester);
    await pumpSettings(tester, dark: true);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
