import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_faculty_repository.dart';
import 'package:rvm_team_app/domain/team_faculty_models.dart';
import 'package:rvm_team_app/features/work/faculty_shared.dart';
import 'package:rvm_team_app/features/work/my_batches_screen.dart';

/// Regression tests for issues_image/issue19: batch cards show the session
/// timing, and the status + search filters narrow the list.
class _MockFacultyRepository extends Mock implements TeamFacultyRepository {}

FacultyBatchList _batches() => FacultyBatchList.fromJson({
      'status': null,
      'counts': {'active': 1, 'upcoming': 0, 'completed': 1},
      'batches': [
        {
          'id': 'b1',
          'name': 'ARTCAM_Morning',
          'status': 'active',
          'start_time': '10:00',
          'end_time': '13:00',
          'days_of_week': ['Monday', 'Wednesday', 'Friday'],
          'students': 5,
          'roster_count': 5,
          'fee_hold_count': 0,
          'attendance_pct': 85,
          'course_short_codes': ['ARTCAM'],
          'courses': [
            {'id': 'c1', 'name': 'ARTCAM', 'short_name': 'ARTCAM', 'modules_total': 4, 'modules_tested': 2, 'progress_pct': 50, 'next_test_module': '3D Modelling'},
          ],
        },
        {
          'id': 'b2',
          'name': 'ARTCAM_Evening',
          'status': 'completed',
          'start_time': '18:00',
          'end_time': '20:00',
          'days_of_week': ['Tuesday', 'Thursday'],
          'students': 3,
          'roster_count': 3,
          'fee_hold_count': 0,
          'course_short_codes': ['ARTCAM'],
          'courses': [],
        },
      ],
    });

void main() {
  late _MockFacultyRepository repo;

  setUp(() {
    repo = _MockFacultyRepository();
    setFacultyRepositoryForTesting(repo);
    when(() => repo.batches(status: any(named: 'status')))
        .thenAnswer((_) async => _batches());
  });
  tearDown(() => setFacultyRepositoryForTesting(null));

  testWidgets('timings show and filters narrow the list', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MyBatchesScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('My batches'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Search batch or course'), findsOneWidget);
    expect(find.textContaining('F-'), findsWidgets);
    expect(find.text('Attendance log'), findsOneWidget);
    expect(find.text('ACTIVE'), findsOneWidget);
    // The active tab is the default; the completed batch is behind its chip.
    expect(find.text('ARTCAM Morning'), findsOneWidget);
    expect(find.text('ARTCAM Evening'), findsNothing);
    expect(find.textContaining('10:00 to 13:00'), findsOneWidget);
    expect(find.textContaining('Mon, Wed, Fri'), findsOneWidget);

    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('ARTCAM Morning'), findsNothing);
    expect(find.text('ARTCAM Evening'), findsOneWidget);
    expect(find.text('COMPLETED'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'evening');
    await tester.pumpAndSettle();
    expect(find.text('ARTCAM Evening'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz-no-match');
    await tester.pumpAndSettle();
    expect(find.textContaining('No batch matches'), findsOneWidget);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'morning');
    await tester.pumpAndSettle();
    expect(find.text('ARTCAM Morning'), findsOneWidget);
    expect(find.text('ARTCAM Evening'), findsNothing);
  });
}
