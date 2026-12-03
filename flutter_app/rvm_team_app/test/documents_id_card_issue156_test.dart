// team_app #156, build plan step 24: Documents and the ID card as template
// passes (kit team.documents, team.id_card): the kit look and order, the real
// strings, data and handlers.
//
// What these pin:
// - Documents: the dark header with Refresh, "Upload" as the one fade (busy
//   while it uploads), the missing mandatory documents as the kit's warning
//   notice, each document as a soft card with its status pill and an outline
//   "Open"; Open copies the secure link, and Upload reaches the server through
//   the type sheet with the picked file.
// - ID card: the flat shell card with its name, employee code and ACTIVE
//   EMPLOYEE in the orange, the verification link, "Share" as the one fade and
//   "Copy link" as the outline pill; Copy link copies the full URL.
// - each at 320 x 568 at text x3, light and dark: no exception and the last
//   control reachable.

import 'dart:async';
import 'dart:convert';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/me/documents_screen.dart';
import 'package:rvm_team_app/features/me/id_card_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.result);
  final FilePickerResult? result;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      result;
}

const _types = [
  DocumentType(
      slug: 'aadhaar', name: 'Aadhaar card', isMandatory: true, essOnly: false),
  DocumentType(slug: 'pan', name: 'PAN card', isMandatory: true, essOnly: false),
  DocumentType(
      slug: 'photo', name: 'Passport photo', isMandatory: false, essOnly: false),
];

const _page = DocumentPage(types: _types, documents: [
  EssDocument(
      id: 'doc-1',
      docType: 'aadhaar',
      fileName: 'aadhaar.pdf',
      status: 'verified'),
  EssDocument(
      id: 'doc-2',
      docType: 'photo',
      fileName: 'me.png',
      status: 'pending'),
]);

const _env = ApiEnvironment(
  schedulerBaseUrl: 'https://scheduler.test/api',
  jobPortalBaseUrl: 'https://jobs.test/api/v1',
  essBaseUrl: 'https://ess.test/api/ess',
);

const _card = IdCard(
  fullName: 'Rishi Ojha',
  employeeCode: 'E-0001',
  designation: 'Counsellor',
  departmentName: 'Sales',
  branchName: 'Faridabad',
  verifyUrl: '/api/ess/id-card/verify/abc',
);

const _link = 'https://ess.test/api/ess/id-card/verify/abc';

void main() {
  setUp(() => getIt.reset());
  tearDown(() => getIt.reset());

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  Widget app(Widget home, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: home,
      );

  void registerDocuments(_MockEssRepository repo) {
    when(() => repo.myDocuments()).thenAnswer((_) async => _page);
    getIt.registerSingleton<EssRepository>(repo);
  }

  void registerCard(_MockEssRepository repo) {
    when(() => repo.myIdCard()).thenAnswer((_) async => _card);
    getIt
      ..registerSingleton<EssRepository>(repo)
      ..registerSingleton<ApiEnvironment>(_env);
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: documents in the kit, Upload the one fade',
        (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      registerDocuments(_MockEssRepository());
      await tester.pumpWidget(app(const DocumentsScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('Upload and track verification'), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Upload'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.text('Still needed'), findsOneWidget);
      expect(find.text('PAN card'), findsOneWidget);
      expect(find.text('aadhaar.pdf'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('me.png'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Open'), findsNWidgets(2));
      expect(find.byType(TeamCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: documents 320 x 568, text x3: last Open reachable',
        (tester) async {
      smallPhone(tester);
      registerDocuments(_MockEssRepository());
      await tester.pumpWidget(app(const DocumentsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The last card (and its Open) is built once its Pending line shows.
      await reach(tester, find.text('Pending'));
      final lastOpen =
          find.widgetWithText(TeamOutlineButton, 'Open').last;
      expect(lastOpen, findsOneWidget);
      await tester.ensureVisible(lastOpen);
      await tester.pumpAndSettle();
      final r = tester.getRect(lastOpen);
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: the ID card in the kit, Share the one fade',
        (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      registerCard(_MockEssRepository());
      await tester.pumpWidget(app(const IdCardScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('ID card'), findsOneWidget);
      expect(find.text('Your employee card'), findsOneWidget);
      expect(find.text('Rishi Ojha'), findsOneWidget);
      expect(find.text('Counsellor'), findsOneWidget);
      expect(find.text('Employee E-0001'), findsOneWidget);
      expect(find.text('Sales · Faridabad'), findsOneWidget);
      expect(find.text('ACTIVE EMPLOYEE'), findsOneWidget);
      expect(find.text('Verification link'), findsOneWidget);
      expect(tester.widget<SelectableText>(find.byType(SelectableText)).data,
          _link);
      expect(find.widgetWithText(TeamFadeButton, 'Share'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(
          find.widgetWithText(TeamOutlineButton, 'Copy link'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: ID card 320 x 568, text x3: Share reachable',
        (tester) async {
      smallPhone(tester);
      registerCard(_MockEssRepository());
      await tester.pumpWidget(app(const IdCardScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.widgetWithText(TeamFadeButton, 'Share'));
    });
  }

  testWidgets('documents loading is the kit skeleton', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    final never = Completer<DocumentPage>();
    when(() => repo.myDocuments()).thenAnswer((_) => never.future);
    getIt.registerSingleton<EssRepository>(repo);
    await tester.pumpWidget(app(const DocumentsScreen()));
    await tester.pump();
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Open copies the secure link', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    when(() => repo.myDocuments()).thenAnswer((_) async => _page);
    when(() => repo.documentFileUrl('doc-1'))
        .thenAnswer((_) async => 'https://files.test/aadhaar.pdf?token=1');
    getIt.registerSingleton<EssRepository>(repo);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(app(const DocumentsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open').first);
    await tester.pumpAndSettle();
    expect(copied, 'https://files.test/aadhaar.pdf?token=1');
    expect(find.text('Secure link copied (valid for 5 minutes).'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Upload picks a type and sends the file', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bytes = Uint8List.fromList('%PDF-1.4 test'.codeUnits);
    FilePicker.platform = _FakeFilePicker(
        FilePickerResult([PlatformFile(name: 'aadhaar.pdf', size: bytes.length, bytes: bytes)]));
    final repo = _MockEssRepository();
    when(() => repo.myDocuments()).thenAnswer((_) async => _page);
    when(() => repo.uploadDocument(
          docType: any(named: 'docType'),
          fileName: any(named: 'fileName'),
          contentType: any(named: 'contentType'),
          base64: any(named: 'base64'),
        )).thenAnswer((_) async => _page.documents.first);
    getIt.registerSingleton<EssRepository>(repo);
    await tester.pumpWidget(app(const DocumentsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Upload'));
    await tester.pumpAndSettle();
    expect(find.text('Aadhaar card'), findsWidgets);
    expect(find.text('PAN card'), findsWidgets);
    expect(find.text('Mandatory'), findsNWidgets(2));
    await tester.tap(find.text('Aadhaar card').last);
    await tester.pumpAndSettle();

    verify(() => repo.uploadDocument(
          docType: 'aadhaar',
          fileName: 'aadhaar.pdf',
          contentType: 'application/pdf',
          base64: base64Encode(bytes),
        )).called(1);
    expect(find.text('Aadhaar card uploaded.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Copy link copies the full URL', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    registerCard(_MockEssRepository());
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(app(const IdCardScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy link'));
    await tester.pumpAndSettle();
    expect(copied, _link);
    expect(find.text('Link copied.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
