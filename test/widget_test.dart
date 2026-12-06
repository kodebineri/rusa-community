// Basic smoke test for the Rusa (MongoDB database client) Flutter app.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/gestures.dart' show kPrimaryButton, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rusa/app_info.dart';
import 'package:rusa/main.dart';
import 'package:rusa/icons/compass_svg_icons.dart';
import 'package:rusa/models/collection_tab.dart';
import 'package:rusa/models/mongo_models.dart';
import 'package:rusa/services/app_preferences.dart';
import 'package:rusa/services/mongo_engine.dart';
import 'package:rusa/theme/compass_density.dart';
import 'package:rusa/theme/compass_theme.dart';
import 'package:rusa/theme/compass_theme_presets.dart';
import 'package:rusa/widgets/collection_tab_bar.dart';
import 'package:rusa/widgets/compass_header.dart';
import 'package:rusa/widgets/compass_icon_button.dart';
import 'package:rusa/widgets/compass_query_bar.dart';
import 'package:rusa/widgets/compass_terminal.dart';
import 'package:rusa/widgets/compass_selectable_text.dart';
import 'package:rusa/widgets/compass_sidebar.dart';
import 'package:rusa/widgets/compass_text_menu.dart';
import 'package:rusa/widgets/modals/about_modal.dart';
import 'package:rusa/widgets/modals/compass_action_sheet.dart';
import 'package:rusa/widgets/modals/compass_modal.dart';
import 'package:rusa/widgets/modals/connection_modal.dart';
import 'package:rusa/widgets/modals/create_index_modal.dart';
import 'package:rusa/widgets/modals/drop_index_modal.dart';
import 'package:rusa/widgets/modals/import_export_modal.dart';
import 'package:rusa/widgets/modals/onboarding_modal.dart';
import 'package:rusa/widgets/modals/insert_document_modal.dart';
import 'package:rusa/widgets/views/aggregations_view.dart';
import 'package:rusa/widgets/views/document_json_view.dart';
import 'package:rusa/widgets/views/document_table_view.dart';
import 'package:rusa/widgets/views/document_tree_view.dart';
import 'package:rusa/widgets/views/indexes_view.dart';
import 'package:rusa/widgets/views/schema_view.dart';
import 'package:rusa/widgets/views/show_ddl_view.dart';

import 'support/modal_harness.dart';

/// Parses the mongosh-flavoured text an editor shows and unwraps the Extended
/// JSON constructors (`ObjectId("...")` / `ISODate("...")`) back to the plain
/// values the engine stores, so tests can compare against `doc.data`.
dynamic unwrapMongoEditorText(String text) =>
    _unwrapExtended(mongoEngine.tolerantParse(text));

dynamic _unwrapExtended(dynamic value) {
  if (value is MongoObjectId) return value.hex;
  if (value is Map) {
    if (value.length == 1 && value[r'$oid'] is String) return value[r'$oid'];
    if (value.length == 1 && value.containsKey(r'$date')) return value[r'$date'];
    return value.map((k, v) => MapEntry(k.toString(), _unwrapExtended(v)));
  }
  if (value is List) return value.map(_unwrapExtended).toList();
  return value;
}

/// A fresh `CompassApp` boots into the connection popup (`_isConnectModalOpen
/// = true`), which covers the shell. Close it before driving the shell, or the
/// taps land on the modal backdrop instead of the header/sidebar/tabs.
Future<void> closeConnectionPopup(WidgetTester tester) async {
  // Let the stored EULA flag load so the first-run cover clears.
  await tester.pump();
  final closeIcon = find.descendant(
    of: find.byType(ConnectionModal),
    matching: find.byWidgetPredicate(
      (w) => w is CompassSvg && w.svgString == CompassSvgIcons.close,
    ),
  );
  if (closeIcon.evaluate().isEmpty) return;
  await tester.tap(closeIcon.first);
  await tester.pump();
  for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
}

/// A standalone [CompassQueryBar] at [width], with a desktop or touch profile,
/// so layout tests can exercise the inline vs. stacked action rows.
Widget queryBarFor({required double width, required bool touch}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (context) => CompassDensity.forWidth(
            width: width,
            touchDevice: touch,
            child: MediaQuery(
              data: MediaQueryData(size: Size(width, 1000.0)),
              child: CompassQueryBar(
                options: QueryFilterOptions(),
                onChangeOptions: (_) {},
                onExecuteQuery: () {},
                onResetQuery: () {},
                optionsExpanded: false,
                onToggleOptions: () {},
                onOpenOverflow: () {},
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A phone-sized frame for layout regression tests: touch density, the default
/// theme, and a vertical scroll view so tall views are not clipped.
Widget phoneFrame(Widget child, Size size) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (context) => CompassDensity.forWidth(
            width: size.width,
            touchDevice: true,
            child: MediaQuery(
              data: MediaQueryData(size: size),
              child: CompassTheme(
                variant: CompassThemeVariant.defaultVariant,
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: SingleChildScrollView(child: child),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Sends a real secondary mouse click to [finder], the desktop way to open a
/// text field's context menu.
///
/// This deliberately goes through Flutter's gesture arena: calling
/// `EditableTextState.toggleToolbar()` directly would pass even when the field
/// is missing `TextSelectionGestureDetectorBuilder`, which is the bug these
/// tests guard against.
Future<void> rightClickOn(WidgetTester tester, Finder finder) async {
  final gesture = await tester.startGesture(
    tester.getCenter(finder),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryButton,
  );
  await gesture.up();
  await tester.pump();
}

void main() {
  // All tests run as a user who has already accepted the EULA, so the first-run
  // gate does not block the app shell. Test 18 overrides this.
  setUp(() {
    SharedPreferences.setMockInitialValues({'eula_accepted': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('AboutModal.appVersion mirrors pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match =
        RegExp(r'^version:\s*(\S+)\s*$', multiLine: true).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml must declare a version');

    final declared = match!.group(1)!; // e.g. "1.0.0+1"
    final parts = declared.split('+');
    expect(AppInfo.version, parts.first,
        reason: 'AppInfo.version must match pubspec (bump both together)');
    expect(AppInfo.buildNumber, parts.length > 1 ? parts[1] : '',
        reason: 'AppInfo.buildNumber must match pubspec');
    expect(AboutModal.appVersion, declared);
  });

  testWidgets('CompassApp builds without error', (WidgetTester tester) async {
    // The app is desktop-first; use a desktop-sized surface.
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();

    // The test environment substitutes a very wide placeholder font, which can
    // make this dense desktop layout report RenderFlex overflow. Those are an
    // artifact of the test font, not real layout errors (the real app bundles
    // Plus Jakarta Sans / JetBrains Mono and renders correctly), so drain any
    // pending overflow exceptions before asserting the tree built.
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.byType(CompassApp), findsOneWidget);
  });

  testWidgets('query bar filter stays editable across empty/non-empty', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    QueryFilterOptions? last;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => MediaQuery(
                data: const MediaQueryData(size: Size(1920.0, 1080.0)),
                child: CompassQueryBar(
                  options: QueryFilterOptions(),
                  onChangeOptions: (updated) => last = updated,
                  onExecuteQuery: () {},
                  onResetQuery: () {},
                  optionsExpanded: false,
                  onToggleOptions: () {},
                  onOpenOverflow: () {},
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final filterField = find.byType(EditableText);
    expect(filterField, findsOneWidget);

    final elementBefore = tester.element(filterField);

    // Typing only validates — nothing is committed until Find is pressed.
    await tester.enterText(filterField, 'abc');
    await tester.pump();
    expect(last, isNull, reason: 'typing must not execute the query');
    // The EditableText element must survive typing...
    expect(identical(tester.element(filterField), elementBefore), isTrue);

    await tester.tap(find.text('Find'));
    await tester.pump();
    expect(last?.filter, 'abc');

    // ...and clearing to empty (backspace to nothing) must NOT recreate it,
    // otherwise the text-input connection is dropped and the field becomes
    // uneditable.
    await tester.enterText(filterField, '');
    await tester.pump();
    expect(identical(tester.element(filterField), elementBefore), isTrue);

    await tester.tap(find.text('Find'));
    await tester.pump();
    expect(last?.filter, '');

    // It must still accept input after having been emptied.
    await tester.enterText(filterField, 'xy');
    await tester.pump();
    expect(identical(tester.element(filterField), elementBefore), isTrue);

    await tester.tap(find.text('Find'));
    await tester.pump();
    expect(last?.filter, 'xy');

    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
  });

  testWidgets('tablet query bar keeps Options/Reset/Find inline',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800.0, 1000.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(queryBarFor(width: 800.0, touch: true));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // One inline row: the stacked layout is the only thing that uses a Wrap.
    expect(find.byType(Wrap), findsNothing);
    expect(find.text('Options'), findsOneWidget);
    expect(find.text('Find'), findsOneWidget);
  });

  testWidgets('a narrow query bar wraps the action buttons',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(600.0, 1000.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(queryBarFor(width: 600.0, touch: true));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.byType(Wrap), findsWidgets);
  });

  testWidgets('CompassInput handles Backspace and arrow keys (needs DefaultTextEditingShortcuts)',
      (WidgetTester tester) async {
    final controller = TextEditingController(text: 'abc');
    addTearDown(controller.dispose);

    // Mirrors main(): the app is wrapped in DefaultTextEditingShortcuts so
    // bare EditableText fields honour Backspace / arrow keys.
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => MediaQuery(
                data: const MediaQueryData(size: Size(800.0, 600.0)),
                child: DefaultTextEditingShortcuts(
                  child: Center(
                    child: SizedBox(
                      width: 400.0,
                      child: CompassInput(controller: controller, placeholder: 'type'),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    // Focus the field by tapping it.
    await tester.tap(find.byType(EditableText));
    await tester.pump();

    controller.selection = const TextSelection.collapsed(offset: 3);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.text, 'ab', reason: 'Backspace should delete the character');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(controller.selection.baseOffset, 1, reason: 'Left arrow should move the caret');

    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
  });

  testWidgets('CompassHeader respects top safe area inset (status / notification bar)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 48.0);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final headerFinder = find.byType(CompassHeader);
    expect(headerFinder, findsOneWidget);

    final headerTopLeft = tester.getTopLeft(headerFinder);
    expect(headerTopLeft.dy, 0.0);

    final titleFinder = find.text('r u s a');
    expect(titleFinder, findsOneWidget);
    final titleTopLeft = tester.getTopLeft(titleFinder);
    expect(titleTopLeft.dy, greaterThanOrEqualTo(48.0),
        reason: 'Header content should be pushed down below the notification bar');
  });

  testWidgets('the shell clears the bottom system inset (navigation bar / home indicator)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(bottom: 34.0);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // The sidebar (and terminal below it) lives inside the shell SafeArea, so
    // nothing the app paints reaches the bottom system inset.
    final sidebar = find.byType(CompassSidebar);
    expect(sidebar, findsOneWidget);
    expect(tester.getRect(sidebar).bottom, lessThanOrEqualTo(1080.0 - 34.0 + 0.001),
        reason: 'shell content should stop above the navigation bar');
  });

  testWidgets('system text scaling is clamped so the dense layout stays usable',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    // The harness's placeholder font is far wider than Inter, so the connection
    // modal's footer overflows in *any* test that boots the shell (also at 1.0);
    // drain it rather than failing on a test-only artefact.
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final scaler = MediaQuery.textScalerOf(
      tester.element(find.byType(CompassHeader)),
    );
    expect(scaler.scale(10.0), closeTo(13.0, 0.001),
        reason: 'an OS scale of 2.0 should be clamped to 1.3');
  });

  testWidgets('the brand mark flips colour with the theme brightness',
      (WidgetTester tester) async {
    Future<Color> markColour(CompassThemeVariant variant) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1920.0, 1080.0)),
            child: CompassTheme(
              variant: variant,
              child: CompassHeader(
                connection: null,
                showResetSample: true,
                onOpenConnectModal: () {},
                onDisconnect: () {},
                isTerminalOpen: false,
                onToggleTerminal: () {},
                themeVariant: variant,
                onSelectTheme: (_) {},
                onToggleMobileSidebar: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final mark = tester
          .widgetList<CompassSvg>(find.byType(CompassSvg))
          .firstWhere((svg) => svg.svgString == CompassSvgIcons.rusa);
      return mark.color!;
    }

    expect(await markColour(CompassThemeVariant.dracula),
        const Color(0xFFFFFFFF),
        reason: 'the mark is white on dark variants');
    expect(await markColour(CompassThemeVariant.monokaiLight),
        const Color(0xFF2B2119),
        reason: 'the mark is near-black on light variants');
  });

  testWidgets('CompassHeader hides Reset Samples button when showResetSample is false',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1920.0, 1080.0)),
          child: CompassHeader(
            connection: ConnectionProfile(id: '1', name: 'Atlas Production', uri: 'mongodb+srv://test'),
            showResetSample: false,
            onOpenConnectModal: () {},
            onDisconnect: () {},
            onResetData: () {},
            isTerminalOpen: false,
            onToggleTerminal: () {},
            themeVariant: CompassThemeVariant.dracula,
            onSelectTheme: (_) {},
            onToggleMobileSidebar: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Reset Samples'), findsNothing);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1920.0, 1080.0)),
          child: CompassHeader(
            connection: ConnectionProfile(id: 'sample-data', name: 'Sample Data', uri: 'mongodb://localhost:27017'),
            showResetSample: true,
            onOpenConnectModal: () {},
            onDisconnect: () {},
            onResetData: () {},
            isTerminalOpen: false,
            onToggleTerminal: () {},
            themeVariant: CompassThemeVariant.dracula,
            onSelectTheme: (_) {},
            onToggleMobileSidebar: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Reset Samples'), findsOneWidget);
  });

  testWidgets('AggregationsView allows editing stage content, adding stages, and running pipeline',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(size: Size(1920.0, 1080.0)),
          child: SingleChildScrollView(
            child: AggregationsView(
              dbName: 'library',
              collName: 'books',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The pipeline starts empty (like Compass).
    expect(find.text('Visual Pipeline Stages'), findsOneWidget);
    expect(find.text('No pipeline stages added yet.'), findsOneWidget);

    // Click 'Add Stage' button
    final addStageBtn = find.text('Add Stage');
    expect(addStageBtn, findsOneWidget);
    await tester.tap(addStageBtn);
    await tester.pumpAndSettle();

    // Verify a stage (and its editor) was added.
    expect(find.text('Stage 1:'), findsOneWidget);
    expect(find.byType(EditableText), findsWidgets);

    // Verify 'Run Pipeline' button is clickable
    final runBtn = find.text('Run Pipeline');
    expect(runBtn, findsOneWidget);
    await tester.tap(runBtn);
    await tester.pumpAndSettle();

    // Verify Results panel is rendered
    expect(find.text('Pipeline Results'), findsOneWidget);
  });

  testWidgets('Run Pipeline executes the raw aggregation script',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    await tester.tap(find.text('Aggregations'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // Switch to Raw mode; its editor does not auto-run on type.
    await tester.tap(find.text('Raw Aggregations'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final rawEditor = find.descendant(
      of: find.byType(AggregationsView),
      matching: find.byType(EditableText),
    );
    expect(rawEditor, findsOneWidget);
    await tester.enterText(
      rawEditor,
      '[{ "\$match": { "published_year": 2019 } }]',
    );
    await tester.pump();

    // The top action-bar button must run the edited script.
    await tester.tap(find.text('Run Pipeline'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.textContaining('1 docs ('), findsWidgets);
  });

  testWidgets('aggregation results preview is paged 20 at a time',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(mongoEngine.resetToDefaults);

    // 50 seeded books + 25 bulk = 75 documents.
    for (var i = 0; i < 25; i++) {
      mongoEngine.insertDocument('library', 'books', {
        '_id': 'bulk-$i',
        'title': 'Bulk $i',
        'isbn': 'bulk-isbn-$i',
        'published_year': 2020,
      });
    }

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    await tester.tap(find.text('Aggregations'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    await tester.tap(find.text('Raw Aggregations'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final rawEditor = find.descendant(
      of: find.byType(AggregationsView),
      matching: find.byType(EditableText),
    );
    await tester.enterText(rawEditor, '[{ "\$match": {} }]');
    await tester.pump();
    await tester.tap(find.text('Run Pipeline'));
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // First page of 20, with the pager showing the seeded + bulk total.
    final total = mongoEngine.getCollection('library', 'books')!.documents.length;
    expect(find.text('1–20 of $total'), findsOneWidget);

    final nextBtn = find.byWidgetPredicate(
      (w) => w is CompassIconButton && w.semanticLabel == 'Next results page',
    );
    expect(nextBtn, findsOneWidget);
    await tester.tap(nextBtn);
    await tester.pump();

    expect(find.text('21–40 of $total'), findsOneWidget);
  });

  testWidgets('selecting collections opens them in tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final tabBar = find.byType(CollectionTabBar);
    expect(tabBar, findsOneWidget);

    // `CompassApp` provides the theme at the root (dark by default) so the
    // strip can follow the dark/light toggle.
    final theme = tester.widget<CompassTheme>(find.byType(CompassTheme));
    expect(theme.isDarkMode, isTrue);

    // `library.books` is open in a tab by default.
    var bar = tester.widget<CollectionTabBar>(tabBar);
    expect(bar.tabs.length, 1);
    expect(bar.activeIndex, 0);
    expect(find.text('1 open'), findsOneWidget);
    expect(find.descendant(of: tabBar, matching: find.text('books')), findsOneWidget);

    // Selecting another collection from the sidebar opens a *new* tab and
    // makes it active.
    await tester.tap(find.text('comments'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    bar = tester.widget<CollectionTabBar>(tabBar);
    expect(bar.tabs.length, 2);
    expect(bar.activeIndex, 1);
    expect(bar.tabs[1].collName, 'comments');
    expect(find.text('2 open'), findsOneWidget);

    // Re-selecting an already-open collection focuses its tab instead of
    // opening a duplicate.
    await tester.tap(
      find.descendant(of: find.byType(CompassSidebar), matching: find.text('books')),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    bar = tester.widget<CollectionTabBar>(tabBar);
    expect(bar.tabs.length, 2, reason: 'an already-open collection must not duplicate');
    expect(bar.activeIndex, 0);

    // Clicking a tab switches back to that collection.
    await tester.tap(find.descendant(of: tabBar, matching: find.text('comments')));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(tester.widget<CollectionTabBar>(tabBar).activeIndex, 1);

    // Closing a tab removes it and activates its neighbour.
    final closeButtons = find.descendant(
      of: tabBar,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.close,
      ),
    );
    expect(closeButtons, findsNWidgets(2));
    await tester.tap(closeButtons.first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    bar = tester.widget<CollectionTabBar>(tabBar);
    expect(bar.tabs.length, 1);
    expect(bar.tabs.single.collName, 'comments');
    expect(bar.activeIndex, 0);
    expect(find.text('1 open'), findsOneWidget);
  });

  testWidgets('collection tab bar follows the selected CompassTheme variant',
      (WidgetTester tester) async {
    const light = CompassThemeVariant.monokaiLight;

    await tester.pumpWidget(
      CompassTheme(
        variant: light,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800.0, 200.0)),
            child: CollectionTabBar(
              tabs: [CollectionTab(dbName: 'library', collName: 'books')],
              activeIndex: 0,
              onSelect: (_) {},
              onClose: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // The outer strip container picks the variant's panel background + border.
    final strip = tester.widget<Container>(
      find.descendant(of: find.byType(CollectionTabBar), matching: find.byType(Container)).first,
    );
    final decoration = strip.decoration as BoxDecoration;
    expect(decoration.color, light.palette.bgPanel);
    expect((decoration.border as Border).bottom.color, light.palette.border);

    // And it still renders the tab contents.
    expect(find.text('books'), findsOneWidget);
    expect(find.text('library'), findsOneWidget);
  });

  testWidgets('options menu lists every theme and applies the selected one',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    Color? headerColor() {
      final header = find.byType(CompassHeader);
      final container = tester.widget<Container>(
        find.descendant(of: header, matching: find.byType(Container)).first,
      );
      return (container.decoration as BoxDecoration).color;
    }

    // Rain Forest Night (dark) is the default.
    expect(tester.widget<CompassTheme>(find.byType(CompassTheme)).variant,
        CompassThemeVariant.rainForestNight);
    expect(headerColor(), CompassThemeVariant.rainForestNight.palette.bgPanel);

    // Open the header options menu (the `⋮` button on desktop).
    final moreButton = find.descendant(
      of: find.byType(CompassHeader),
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.moreVertical,
      ),
    );
    expect(moreButton, findsOneWidget);
    await tester.tap(moreButton);
    await tester.pump();

    // Every variant is offered, grouped under the dark / light headings.
    for (final variant in CompassThemeVariant.values) {
      expect(find.text(variant.label), findsOneWidget,
          reason: '${variant.label} must be listed in the options menu');
    }
    expect(find.text('DARK THEMES'), findsOneWidget);
    expect(find.text('LIGHT THEMES'), findsOneWidget);
    // The menu sits above Report Bug.
    expect(find.text('Report Bug'), findsOneWidget);

    // Selecting a light theme applies it to the whole chrome.
    await tester.tap(find.text(CompassThemeVariant.monokaiLight.label));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(tester.widget<CompassTheme>(find.byType(CompassTheme)).variant,
        CompassThemeVariant.monokaiLight,
        reason: 'the root theme must switch to the selected variant');
    expect(headerColor(), CompassThemeVariant.monokaiLight.palette.bgPanel,
        reason: 'the header chrome must follow the selected palette');
  });

  testWidgets('content views follow the selected light theme (documents, aggregations, schema, indexes)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    const light = CompassThemeVariant.materialLight;

    // Switch to a light theme through the header options menu.
    await tester.tap(
      find.descendant(
        of: find.byType(CompassHeader),
        matching: find.byWidgetPredicate(
          (w) => w is CompassSvg && w.svgString == CompassSvgIcons.moreVertical,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text(light.label));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(tester.widget<CompassTheme>(find.byType(CompassTheme)).variant, light);

    // Surfaces from the dark (Dracula) palette that must never appear once a
    // light theme is selected. (`bgApp` == `bgInput` and `bgSidebar` ==
    // `bgPanel` in the palette, so list the distinct values only.)
    const dark = CompassThemeVariant.dracula;
    final darkSurfaces = <Color>{
      dark.palette.bgApp,
      dark.palette.bgSidebar,
      dark.palette.bgSubtle,
      dark.palette.bgHover,
    };

    // Every opaque surface currently in the tree must use the light palette,
    // and there must be at least one light panel (so the check can't pass
    // vacuously on an empty tree).
    void expectLightSurfaces(String section) {
      var lightPanels = 0;
      for (final container in tester.widgetList<Container>(find.byType(Container))) {
        Color? color = container.color;
        final decoration = container.decoration;
        if (decoration is BoxDecoration && decoration.color != null) {
          color = decoration.color;
        }
        if (color == null) continue;
        expect(darkSurfaces.contains(color), isFalse,
            reason: '$section (light theme): a surface still uses a dark colour $color');
        if (color == light.palette.bgPanel) lightPanels++;
      }
      expect(lightPanels, greaterThan(0),
          reason: '$section (light theme): expected at least one light panel surface');
    }

    Future<void> selectSection(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump();
      for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    }

    // `library.books` is open by default, starting on Documents.
    expectLightSurfaces('documents');

    await selectSection('Aggregations');
    expectLightSurfaces('aggregations');

    await selectSection('Schema');
    expectLightSurfaces('schema');

    await selectSection('Indexes');
    expectLightSurfaces('indexes');
  });

  testWidgets(
      'tree-mode copy icon opens a popup with the copied value and an Insert Document button',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // The engine is a shared singleton; restore the seed data afterwards.
    addTearDown(mongoEngine.resetToDefaults);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final booksColl = mongoEngine.getCollection('library', 'books')!;
    final originalCount = booksColl.documents.length;
    expect(originalCount, greaterThan(0));

    // The tree lazy-builds only the cards in view, so assert against the
    // rendered cards rather than the whole (50-document) collection.
    final copyIcon = find.descendant(
      of: find.byType(DocumentTreeView),
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.copy,
      ),
    );
    expect(copyIcon, findsWidgets);

    await tester.tap(copyIcon.first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final modal = find.byType(InsertDocumentModal);

    // Clone mode: both the dialog title and its primary action read
    // "Insert Document" (and it is not an edit dialog).
    expect(
      find.descendant(of: modal, matching: find.text('Insert Document')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: modal, matching: find.text('Edit Document')),
      findsNothing,
    );

    // Copying alone must not insert anything — the popup awaits confirmation.
    expect(booksColl.documents.length, originalCount);

    // The popup is pre-filled with the copied document's value, but with a
    // fresh _id so the copy can actually be inserted.
    final editor = find.descendant(
      of: modal,
      matching: find.byType(EditableText),
    );
    expect(editor, findsOneWidget);
    final parsed = unwrapMongoEditorText(
      tester.widget<EditableText>(editor).controller.text,
    ) as Map<String, dynamic>;
    final existingIds = booksColl.documents.map((d) => d.id).toSet();
    expect(
      existingIds.contains(parsed['_id']),
      isFalse,
      reason: 'the copy must carry a fresh _id',
    );
    bool isCopyOf(Map<String, dynamic> candidate, MongoDocument doc) {
      final a = Map<String, dynamic>.from(candidate)..remove('_id');
      final b = Map<String, dynamic>.from(
        _unwrapExtended(doc.data) as Map<String, dynamic>,
      )..remove('_id');
      return jsonEncode(a) == jsonEncode(b);
    }

    expect(
      booksColl.documents.any((d) => isCopyOf(parsed, d)),
      isTrue,
      reason: 'the popup must show the same value as the copied document',
    );

    // Inserting the unchanged copy collides with the unique isbn index: the
    // failure must surface inside the popup instead of being swallowed.
    final insertBtn = find.descendant(
      of: modal,
      matching: find.widgetWithText(CompassPrimaryButton, 'Insert Document'),
    );
    expect(insertBtn, findsOneWidget);

    await tester.tap(insertBtn);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(
      find.descendant(of: modal, matching: find.textContaining('E11000')),
      findsOneWidget,
      reason: 'the duplicate-key error must be shown in the popup',
    );
    expect(booksColl.documents.length, originalCount);

    // Editing the conflicting field and confirming inserts the copy as a new
    // document; the popup then closes.
    final edited = Map<String, dynamic>.from(parsed)
      ..['isbn'] = '978-0-00-000000-1';
    await tester.enterText(editor, jsonEncode(edited));
    await tester.pump();

    await tester.tap(insertBtn);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(
      find.descendant(of: modal, matching: find.text('Insert Document')),
      findsNothing,
      reason: 'the popup must close after a successful insert',
    );
    expect(booksColl.documents.length, originalCount + 1);
    expect(
      booksColl.documents.any((d) => d.data['isbn'] == '978-0-00-000000-1'),
      isTrue,
    );
    // The inserted document can be past the first rendered page, so verify
    // persistence in the engine and keep the fresh-id guarantee there.
    final inserted = booksColl.documents.firstWhere(
      (d) => d.data['isbn'] == '978-0-00-000000-1',
    );
    expect(existingIds.contains(inserted.id), isFalse);
  });

  testWidgets('Analyze Schema button shows progress and re-runs the analysis',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // The engine is a shared singleton; this test mutates it directly, so
    // restore the seed data afterwards.
    addTearDown(mongoEngine.resetToDefaults);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // Opening the Schema section auto-runs an analysis: the button is
    // disabled and shows "Analyzing..." until the simulated 250 ms pass
    // completes (library.books is selected by default).
    await tester.tap(find.text('Schema').first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final schemaView = find.byType(SchemaView);
    expect(schemaView, findsOneWidget);
    expect(
      find.descendant(of: schemaView, matching: find.text('Analyzing...')),
      findsOneWidget,
      reason: 'the button must show progress while the analysis runs',
    );
    expect(
      find.descendant(of: schemaView, matching: find.text('Analyze Schema')),
      findsNothing,
    );

    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(
      find.descendant(of: schemaView, matching: find.text('Analyze Schema')),
      findsOneWidget,
      reason: 'the button must return to idle once the analysis finishes',
    );
    // The seed books documents have a `title` field, so its card renders.
    expect(
      find.descendant(of: schemaView, matching: find.text('title')),
      findsOneWidget,
    );

    // Insert a document with a brand-new top-level field behind the view's
    // back: the displayed schema is stale until Analyze Schema is pressed.
    mongoEngine.insertDocument('library', 'books', {
      'title': 'Schema Probe',
      'analyzer_probe': 'probe',
    });
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(
      find.descendant(of: schemaView, matching: find.text('analyzer_probe')),
      findsNothing,
      reason: 'the schema must not refresh without an explicit re-analysis',
    );

    // Pressing Analyze Schema flips back into the analyzing state, then the
    // re-run analysis picks up the newly inserted field.
    await tester.tap(
      find.descendant(of: schemaView, matching: find.text('Analyze Schema')),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(
      find.descendant(of: schemaView, matching: find.text('Analyzing...')),
      findsOneWidget,
      reason: 'the button must be disabled again while re-analyzing',
    );

    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(
      find.descendant(of: schemaView, matching: find.text('Analyze Schema')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: schemaView, matching: find.text('analyzer_probe')),
      findsOneWidget,
      reason: 'the re-analysis must surface the new field',
    );
    expect(
      find.descendant(
        of: schemaView,
        matching: find.text('Analyzed 10 unique fields in books'),
      ),
      findsOneWidget,
      reason: 'the header count must reflect the refreshed analysis',
    );
  });

  testWidgets('Create Index modal creates an index and reports duplicate names',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Indexes live on the shared engine singleton; restore the seed afterwards.
    addTearDown(mongoEngine.resetToDefaults);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // Switch to the Indexes section (library.books is selected by default).
    await tester.tap(find.text('Indexes').first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final books = mongoEngine.getCollection('library', 'books')!;
    final originalIndexCount = books.indexes.length;

    // The Create Index button must open the modal (it was a no-op stub before).
    await tester.tap(find.text('Create Index'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final modal = find.byType(CreateIndexModal);
    expect(modal, findsOneWidget);
    expect(
      find.descendant(of: modal, matching: find.text('Create New Index')),
      findsOneWidget,
    );

    // An empty field name is rejected and the modal stays open.
    final createButton = find.descendant(
      of: modal,
      matching: find.widgetWithText(CompassPrimaryButton, 'Create'),
    );
    await tester.tap(createButton);
    await tester.pump();
    expect(
      find.descendant(of: modal, matching: find.text('Field name is required')),
      findsOneWidget,
    );
    expect(books.indexes.length, originalIndexCount);

    // Fill the form: descending, unique `year` index.
    final fieldInput = find.descendant(of: modal, matching: find.byType(EditableText));
    await tester.enterText(fieldInput, 'year');
    await tester.pump();
    await tester.tap(find.descendant(of: modal, matching: find.text('-1 (Descending)')));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: modal,
        matching: find.text('Create as Unique Index (Rejects duplicate values)'),
      ),
    );
    await tester.pump();

    await tester.tap(createButton);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // The modal closed and both the engine and the table show the new index.
    expect(
      find.descendant(of: modal, matching: find.text('Create New Index')),
      findsNothing,
    );
    expect(books.indexes.length, originalIndexCount + 1);
    final created = books.indexes.firstWhere((i) => i.name == 'year_-1');
    expect(created.unique, isTrue);
    expect(created.keys['year'], -1);
    expect(find.text('year_-1'), findsOneWidget);
    expect(find.text('{year: -1}'), findsOneWidget);

    // A second attempt with the same field + direction hits the engine's name
    // collision check and surfaces the React error text in the modal banner.
    await tester.tap(find.text('Create Index'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await tester.enterText(fieldInput, 'year');
    await tester.pump();
    await tester.tap(find.descendant(of: modal, matching: find.text('-1 (Descending)')));
    await tester.pump();
    await tester.tap(createButton);
    await tester.pump();
    expect(
      find.descendant(
        of: modal,
        matching: find.text('An index with this name or key pattern already exists'),
      ),
      findsOneWidget,
    );
    expect(books.indexes.length, originalIndexCount + 1);
  });

  testWidgets('Drop Index modal removes a non-protected index after confirmation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(mongoEngine.resetToDefaults);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    await tester.tap(find.text('Indexes').first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final books = mongoEngine.getCollection('library', 'books')!;
    final originalIndexCount = books.indexes.length;
    expect(books.indexes.any((i) => i.name == 'isbn_1'), isTrue);
    expect(find.text('Protected'), findsOneWidget); // the `_id_` row

    // One trash button per droppable index; `_id_` is protected instead.
    final trashIcons = find.descendant(
      of: find.byType(IndexesView),
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.trash,
      ),
    );
    expect(trashIcons, findsNWidgets(originalIndexCount - 1));

    final modal = find.byType(DropIndexModal);

    // The first trash button belongs to the isbn_1 row (seed order: _id_, isbn_1, ...).
    await tester.tap(trashIcons.first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(
      find.descendant(of: modal, matching: find.text('Drop Index')),
      findsNWidgets(2), // header title + danger button
    );
    expect(find.descendant(of: modal, matching: find.text('isbn_1')), findsOneWidget);

    // Cancel keeps the index.
    await tester.tap(
      find.descendant(
        of: modal,
        matching: find.widgetWithText(CompassSecondaryButton, 'Cancel'),
      ),
    );
    await tester.pump();
    expect(find.descendant(of: modal, matching: find.text('isbn_1')), findsNothing);
    expect(books.indexes.length, originalIndexCount);

    // Re-open and confirm the drop.
    await tester.tap(trashIcons.first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await tester.tap(
      find.descendant(
        of: modal,
        matching: find.widgetWithText(CompassDangerButton, 'Drop Index'),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.descendant(of: modal, matching: find.text('isbn_1')), findsNothing);
    expect(books.indexes.any((i) => i.name == 'isbn_1'), isFalse);
    expect(books.indexes.length, originalIndexCount - 1);
    expect(find.text('isbn_1'), findsNothing);
    expect(trashIcons, findsNWidgets(originalIndexCount - 2));
    expect(find.text('Protected'), findsOneWidget); // `_id_` is untouched
  });

  testWidgets('tree view starts with data structures collapsed', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final tree = find.byType(DocumentTreeView);
    expect(tree, findsOneWidget);

    final chevronDown = find.descendant(
      of: tree,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.chevronDown,
      ),
    );
    final chevronRight = find.descendant(
      of: tree,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.chevronRight,
      ),
    );

    // Every Object/Array node starts collapsed. The document list is lazy, so
    // derive the expected counts from the cards actually built on screen.
    final twoItemSummaries =
        find.descendant(of: tree, matching: find.text('[ ... 2 items ]'));
    final collapsedCount = chevronRight.evaluate().length;
    final twoItemCount = twoItemSummaries.evaluate().length;
    expect(collapsedCount, greaterThan(0));
    expect(twoItemCount, greaterThan(0));
    expect(chevronDown, findsNothing, reason: 'no node starts expanded');
    expect(find.descendant(of: tree, matching: find.text('0:')), findsNothing);

    // Expanding one array reveals its items and swaps the chevron.
    await tester.tap(chevronRight.first);
    await tester.pump();
    expect(chevronDown, findsOneWidget);
    expect(chevronRight, findsNWidgets(collapsedCount - 1));
    expect(twoItemSummaries, findsNWidgets(twoItemCount - 1));
    expect(find.descendant(of: tree, matching: find.text('0:')), findsOneWidget);
    expect(find.descendant(of: tree, matching: find.text('1:')), findsOneWidget);

    // Collapsing it again restores the summary.
    await tester.tap(chevronDown);
    await tester.pump();
    expect(chevronDown, findsNothing);
    expect(twoItemSummaries, findsNWidgets(twoItemCount));
  });

  testWidgets('json view edit button saves changes to the document',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // The engine is a shared singleton; restore the seed data afterwards.
    addTearDown(mongoEngine.resetToDefaults);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // Switch the documents view to JSON.
    await tester.tap(find.text('JSON'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final jsonView = find.byType(DocumentJsonView);
    expect(jsonView, findsOneWidget);

    final books = mongoEngine.getCollection('library', 'books')!;
    final firstId = books.documents.first.id;

    // One pencil per rendered document card (the list is lazy-built).
    final editIcon = find.descendant(
      of: jsonView,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.pencil,
      ),
    );
    expect(editIcon, findsWidgets);
    final renderedEditIcons = editIcon.evaluate().length;

    // Tapping the pencil opens the inline JSON editor for that card.
    await tester.tap(editIcon.first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // Read-only JSON bodies are also selectable EditableTexts, so scope the
    // finder to the one field that actually accepts input.
    final editor = find.descendant(
      of: jsonView,
      matching: find.byWidgetPredicate(
        (w) => w is EditableText && !w.readOnly,
      ),
    );
    expect(editor, findsOneWidget, reason: 'the card body must become editable');
    // Only the edited card swaps its pencil for Save/Cancel.
    expect(editIcon, findsNWidgets(renderedEditIcons - 1));

    final edited = unwrapMongoEditorText(
      tester.widget<EditableText>(editor).controller.text,
    ) as Map<String, dynamic>;
    edited['copies_available'] = 1234;
    edited.remove('rating'); // deleting a field must delete it persistently
    await tester.enterText(editor, jsonEncode(edited));
    await tester.pump();

    // Save (check icon).
    final saveIcon = find.descendant(
      of: jsonView,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.check,
      ),
    );
    expect(saveIcon, findsOneWidget);
    await tester.tap(saveIcon);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final saved = books.documents.firstWhere((d) => d.id == firstId);
    expect(saved.data['copies_available'], 1234,
        reason: 'the edited field must be persisted to the engine');
    expect(saved.data.containsKey('rating'), isFalse,
        reason: 'a field removed from the JSON must be removed persistently');
    expect(saved.id, firstId,
        reason: 'the document identity must be preserved');
    // The editor closes and the pencil returns; only the read-only selectable
    // bodies remain.
    expect(
      find.descendant(
        of: jsonView,
        matching: find.byWidgetPredicate(
          (w) => w is EditableText && !w.readOnly,
        ),
      ),
      findsNothing,
    );
    expect(editIcon, findsNWidgets(renderedEditIcons));
  });

  testWidgets('updateMany with a plain map replaces matched documents',
      (WidgetTester tester) async {
    // Restore the mutated seed data afterwards.
    addTearDown(mongoEngine.resetToDefaults);

    final books = mongoEngine.getCollection('library', 'books')!;
    final firstId = books.documents.first.id;
    final secondId = books.documents[1].id;

    // A non-operator update document is a full replacement (`$set` still merges).
    final replaced = mongoEngine.updateMany(
      'library',
      'books',
      {'_id': firstId},
      {'title': 'Rewritten', 'copies_available': 7},
    );
    expect(replaced, 1);

    final first = books.documents.firstWhere((d) => d.id == firstId);
    expect(first.data['title'], 'Rewritten');
    expect(first.data['copies_available'], 7);
    expect(first.id, firstId);
    expect(first.data.containsKey('author'), isFalse,
        reason: 'a plain update document replaces, it does not merge');
    expect(first.data.containsKey('rating'), isFalse);

    // Documents that did not match the filter are untouched.
    final second = books.documents.firstWhere((d) => d.id == secondId);
    expect(second.data['title'], isNot('Rewritten'));

    // An operator update still merges.
    mongoEngine.updateMany(
      'library',
      'books',
      {'_id': firstId},
      {'\$set': {'copies_available': 9}},
    );
    final merged = books.documents.firstWhere((d) => d.id == firstId);
    expect(merged.data['copies_available'], 9);
    expect(merged.data['title'], 'Rewritten',
        reason: r'an $set update must not remove other fields');
  });

  // Text inside the welcome tour (the shell behind it is still mounted, so
  // finders have to be scoped or they match the sidebar too).
  Finder inTour(Finder finder) => find.descendant(
        of: find.byType(OnboardingModal),
        matching: finder,
      );

  /// Pumps until [finder] matches (the licence body is loaded from the asset
  /// bundle asynchronously, so a fixed number of pumps is flaky under load).
  Future<void> pumpUntilFound(WidgetTester tester, Finder finder,
      {int maxPumps = 30}) async {
    for (var i = 0; i < maxPumps; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump();
    }
  }

  testWidgets('first-time user lands on the welcome tour and accepts the EULA',
      (WidgetTester tester) async {
    // A brand-new install: nothing stored yet.
    SharedPreferences.setMockInitialValues(const {});
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // Slide 1 — welcome. The connect popup must NOT be auto-opened: the tour
    // tells the user to explore the sample data first.
    expect(find.byType(OnboardingModal), findsOneWidget);
    expect(inTour(find.text('1 / 4')), findsOneWidget);
    expect(inTour(find.text('a MongoDB database client')), findsOneWidget);
    expect(find.text('Connect to MongoDB'), findsNothing);

    // Slide 2 — the bundled sample databases.
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(inTour(find.text('Sample data is already here')), findsOneWidget);
    expect(inTour(find.text('library')), findsOneWidget);
    expect(inTour(find.text('social_networks')), findsOneWidget);

    // Slide 3 — the theme preview applies immediately and is remembered.
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(inTour(find.text('Pick a look')), findsOneWidget);
    await tester.tap(find.text('Sunny Rain Forest'));
    await tester.pump();
    expect(tester.widget<CompassTheme>(find.byType(CompassTheme)).variant,
        CompassThemeVariant.sunnyRainForest);

    // Slide 4 — the full licence, inline, with a required acceptance box.
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(inTour(find.text('Accept License Agreement')), findsOneWidget);
    expect(inTour(find.text('Done')), findsOneWidget);

    // The whole licence is rendered inline (no "read full text" toggle).
    final licenceBody =
        inTour(find.textContaining('LICENSE GRANT', findRichText: true));
    await pumpUntilFound(tester, licenceBody);
    expect(
      licenceBody,
      findsWidgets,
      reason: 'the full EULA.md is shown inline',
    );
    expect(tester.takeException(), isNull,
        reason: 'the full licence must not overflow the slide');

    // Nothing is persisted until the user accepts.
    expect(
      (await SharedPreferences.getInstance()).getBool('eula_accepted'),
      isNull,
    );

    // The Done button is disabled until the acceptance box is ticked.
    CompassPrimaryButton doneButton() => tester.widget<CompassPrimaryButton>(
          find.ancestor(
            of: find.text('Done'),
            matching: find.byType(CompassPrimaryButton),
          ),
        );
    expect(doneButton().onTap, isNull,
        reason: 'Done must be disabled before the EULA is accepted');

    // Tapping it before accepting does nothing.
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(find.text('Accept License Agreement'), findsOneWidget,
        reason: 'the tour must not close before the licence is accepted');
    expect(
      (await SharedPreferences.getInstance()).getBool('eula_accepted'),
      isNull,
    );

    // Accept, then finish. The full licence is long, so the acceptance box
    // sits below the fold — scroll to it first.
    final acceptBox =
        find.text('I accept the End User License Agreement (EULA).');
    await tester.ensureVisible(acceptBox);
    await tester.pump();
    await tester.tap(acceptBox);
    await tester.pump();
    expect(doneButton().onTap, isNotNull,
        reason: 'ticking the box must enable Done');
    await tester.tap(find.text('Done'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // The tour is gone, consent is stored, and the user gets the connect popup
    // over an empty workspace: the bundled sample data must not look like an
    // implicit connection.
    expect(find.text('Accept License Agreement'), findsNothing);
    expect(find.text('Connect to MongoDB'), findsOneWidget,
        reason: 'finishing the tour must offer a connection');
    expect(find.text('Select a collection to view data'), findsOneWidget,
        reason: 'no sample-data collection may be open behind the popup');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('eula_accepted'), isTrue);
    expect(prefs.getBool('onboarding_done'), isTrue,
        reason: 'the "don\'t show this again" box is ticked by default');
    expect(prefs.getString('theme_variant'), 'sunnyRainForest',
        reason: 'the theme picked in the tour is persisted for next launch');

    // Dismissing the popup leaves the empty workspace, not the sample data.
    await closeConnectionPopup(tester);
    expect(find.text('Connect to MongoDB'), findsNothing);
    expect(find.text('Select a collection to view data'), findsOneWidget);
  });

  testWidgets('the welcome tour content is vertically centered',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(const {});
    tester.view.physicalSize = const Size(1200.0, 900.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final body = tester.getRect(find.descendant(
      of: find.byType(OnboardingModal),
      matching: find.byType(SingleChildScrollView),
    ));
    final content = tester.getRect(find.descendant(
      of: find.byType(OnboardingModal),
      matching: find.byType(AnimatedSwitcher),
    ));

    // The slide must size to its content (a `mainAxisSize: max` Column would
    // fill the body and pin its children to the top).
    expect(
      content.height,
      lessThan(body.height * 0.8),
      reason: 'the slide should size to its content, not fill the body',
    );
    // …and sit in the middle of the body.
    expect(
      (content.center.dy - body.center.dy).abs(),
      lessThan(40.0),
      reason: 'the slide should be centered in the body, not pinned to the top',
    );
  });

  testWidgets('the terms slide fits a small window without overflowing',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(const {});
    tester.view.physicalSize = const Size(400.0, 800.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // The footer (Back + dots + primary) must fit a 400 px window.
    expect(find.text('Accept License Agreement'), findsOneWidget);
    expect(tester.takeException(), isNull,
        reason: 'the terms slide must not overflow a narrow window');

    // The acceptance box toggles and enables the primary action.
    final acceptBox =
        find.text('I accept the End User License Agreement (EULA).');
    await tester.ensureVisible(acceptBox);
    await tester.pump();
    await tester.tap(acceptBox);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Tick the box above to continue.'), findsNothing,
        reason: 'ticking the box should enable the primary action');
  });

  testWidgets("the welcome tour's Skip jumps to the licence slide",
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(const {});
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(inTour(find.text('1 / 4')), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // Skip never bypasses consent: it lands *on* the licence slide.
    expect(find.text('Accept License Agreement'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    // Still a first-time user, so nothing is stored yet.
    expect(
      (await SharedPreferences.getInstance()).getBool('eula_accepted'),
      isNull,
    );
  });

  testWidgets('unticking "don\'t show this again" replays the tour without re-asking for consent',
      (WidgetTester tester) async {
    // Consent given, but the user asked to see the tour again.
    SharedPreferences.setMockInitialValues(
        {'eula_accepted': true, 'onboarding_done': false});
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(inTour(find.text('1 / 4')), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // Already accepted: no acceptance box, and Done is enabled.
    expect(
      find.text('I accept the End User License Agreement (EULA).'),
      findsNothing,
      reason: 'consent is already given, so there is no acceptance box',
    );
    expect(find.text('Done'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.text('Accept License Agreement'), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('onboarding_done'),
        isFalse,
        reason: 'the box stays unticked, so the tour replays next time');
  });

  testWidgets('a returning user skips the tour and gets the connect popup',
      (WidgetTester tester) async {
    // The default setUp stores eula_accepted only — the upgrade case, where no
    // onboarding_done key exists yet.
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.textContaining('1 / 4'), findsNothing);
    expect(find.text('Connect to MongoDB'), findsOneWidget,
        reason: 'without the tour the connect popup still opens at boot');

    await closeConnectionPopup(tester);
    expect(find.text('Connect to MongoDB'), findsNothing);
  });

  testWidgets('disconnecting returns to the connect popup with an empty workspace',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // Connect to the bundled sample data from the popup's card (the only
    // CompassPrimaryButton inside the "Local Sample Datasets" container).
    final sampleCard = find
        .ancestor(
          of: find.text('Local Sample Datasets'),
          matching: find.byType(Container),
        )
        .first;
    final sampleConnect = find.descendant(
      of: sampleCard,
      matching: find.byType(CompassPrimaryButton),
    );
    expect(sampleConnect, findsOneWidget);
    await tester.ensureVisible(sampleConnect);
    await tester.pump();
    await tester.tap(sampleConnect);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.text('Select a collection to view data'), findsNothing);

    await tester.tap(find.text('Disconnect'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.text('Connect to MongoDB'), findsOneWidget,
        reason: 'disconnecting must offer a connection');
    expect(find.text('Select a collection to view data'), findsOneWidget,
        reason: 'the local sample data must not be the post-disconnect view');

    await closeConnectionPopup(tester);
    expect(find.text('Select a collection to view data'), findsOneWidget);
  });

  testWidgets('the theme stored on the device is restored on the next launch',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(
        {'eula_accepted': true, 'theme_variant': 'monokaiLight'});
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    expect(tester.widget<CompassTheme>(find.byType(CompassTheme)).variant,
        CompassThemeVariant.monokaiLight);
  });

  testWidgets('"Show Welcome Screen" in the header menu replays the tour',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(CompassHeader),
        matching: find.byWidgetPredicate(
          (w) => w is CompassSvg && w.svgString == CompassSvgIcons.moreVertical,
        ),
      ),
    );
    await tester.pump();

    // The entry sits above About.
    expect(find.text('Show Welcome Screen'), findsOneWidget);
    await tester.tap(find.text('Show Welcome Screen'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.text('1 / 4'), findsOneWidget);
  });

  testWidgets('saved connections can be edited from the connect popup',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final modal = find.byType(ConnectionModal);
    expect(modal, findsOneWidget);

    // One edit (pencil) button per saved connection, alongside delete.
    final editIcons = find.descendant(
      of: modal,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.pencil,
      ),
    );
    expect(editIcons, findsNWidgets(2));

    // Edit the second saved connection (Atlas), whose URI differs from the
    // default form values, so the assertion is meaningful.
    await tester.ensureVisible(editIcons.last);
    await tester.pump();
    await tester.tap(editIcons.last);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final texts = find
        .descendant(of: modal, matching: find.byType(EditableText))
        .evaluate()
        .map((e) => (e.widget as EditableText).controller.text)
        .toList();
    expect(texts, contains('mongodb+srv://admin@cluster0.mongodb.net/test'));
    expect(texts, contains('Atlas Production ReplicaSet'));

    // The footer switches to an in-place update while editing.
    expect(find.text('Update & Connect'), findsOneWidget);
    expect(
      find.textContaining('Editing “Atlas Production ReplicaSet”'),
      findsOneWidget,
    );
  });

  test('saved connections round-trip through AppPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final appPrefs = AppPreferences();
    final profile = ConnectionProfile(
      id: 'persisted-1',
      name: 'Persisted Cluster',
      uri: 'mongodb://user:secret@db.example.com:27017/app',
      color: '#112233',
      favorite: true,
      lastConnected: 'Just now',
      readOnly: true,
    );

    await appPrefs.setSavedConnections([profile]);
    final loaded = await AppPreferences().load();

    expect(loaded.savedConnections, isNotNull);
    final restored = loaded.savedConnections!.single;
    expect(restored.id, 'persisted-1');
    expect(restored.name, 'Persisted Cluster');
    expect(restored.uri, 'mongodb://user:secret@db.example.com:27017/app');
    expect(restored.color, '#112233');
    expect(restored.favorite, isTrue);
    expect(restored.lastConnected, 'Just now');
    expect(restored.readOnly, isTrue);

    // The profile JSON must not also be left in plaintext preferences.
    final rawPrefs = await SharedPreferences.getInstance();
    expect(rawPrefs.getString(AppPreferences.savedConnectionsKey), isNull);

    // Deleting every profile must persist an empty list, not remove the key:
    // otherwise the built-in sample profiles would reappear on next launch.
    await appPrefs.setSavedConnections([]);
    final cleared = await AppPreferences().load();
    expect(cleared.savedConnections, isEmpty);
  });

  test('legacy plaintext connections migrate to secure storage', () async {
    final profile = ConnectionProfile(
      id: 'legacy-1',
      name: 'Legacy Profile',
      uri: 'mongodb://legacy.example.com:27017/db',
    );
    SharedPreferences.setMockInitialValues({
      AppPreferences.savedConnectionsKey: jsonEncode([profile.toJson()]),
    });
    FlutterSecureStorage.setMockInitialValues({});

    final loaded = await AppPreferences().load();
    expect(loaded.savedConnections!.single.name, 'Legacy Profile');

    // The plaintext copy must be gone, and a second load must read the
    // keystore-backed copy.
    final rawPrefs = await SharedPreferences.getInstance();
    expect(rawPrefs.getString(AppPreferences.savedConnectionsKey), isNull);
    final reloaded = await AppPreferences().load();
    expect(reloaded.savedConnections!.single.name, 'Legacy Profile');
  });

  testWidgets('saved connections are restored from device storage',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final profile = ConnectionProfile(
      id: 'persisted-1',
      name: 'Persisted Cluster',
      uri: 'mongodb://user:secret@db.example.com:27017/app',
    );
    SharedPreferences.setMockInitialValues({'eula_accepted': true});
    FlutterSecureStorage.setMockInitialValues({
      AppPreferences.savedConnectionsKey: jsonEncode([profile.toJson()]),
    });

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final modal = find.byType(ConnectionModal);
    expect(modal, findsOneWidget);
    expect(
      find.descendant(of: modal, matching: find.text('Persisted Cluster')),
      findsOneWidget,
      reason: 'a profile saved on a previous launch must reappear',
    );
  });

  testWidgets('the URI field copy button copies the connection string',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final modal = find.byType(ConnectionModal);
    expect(modal, findsOneWidget);

    final copyIcon = find.descendant(
      of: modal,
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.copy,
      ),
    );
    expect(copyIcon, findsWidgets);

    await tester.tap(copyIcon.first);
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(copied, contains('mongodb://localhost:27017'));

    // The icon swaps to a checkmark to confirm the copy.
    expect(
      find.descendant(
        of: modal,
        matching: find.byWidgetPredicate(
          (w) => w is CompassSvg && w.svgString == CompassSvgIcons.check,
        ),
      ),
      findsWidgets,
    );

    // Let the 2-second reset timer fire so no timer is left pending.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
      'the authentication database defaults to admin and scopes a credential URI',
      (WidgetTester tester) async {
    const size = Size(1200.0, 1000.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ConnectionProfile? saved;
    await tester.pumpWidget(
      modalHarness(
        size: size,
        touch: false,
        child: ConnectionModal(
          isOpen: true,
          onClose: () {},
          savedConnections: const [],
          onConnect: (_) async => 'stubbed failure',
          onSaveConnection: (profile) => saved = profile,
          onDeleteConnection: (_) {},
          onConnectSampleData: () {},
        ),
      ),
    );
    await tester.pump();

    final advanced = find.text('Advanced Connection Options');
    await tester.ensureVisible(advanced);
    await tester.pump();
    await tester.tap(advanced);
    await tester.pump();

    // URI, Name, Host, Port, Auth Username, Auth Password, Auth Database.
    final inputs =
        tester.widgetList<CompassInput>(find.byType(CompassInput)).toList();
    expect(inputs.length, greaterThanOrEqualTo(7));
    expect(inputs[6].controller.text, 'admin');

    final saveAndConnect = find.text('Save & Connect');
    inputs[0].controller.text = 'mongodb://user:pass@db.example.com:27017/app';
    await tester.pump();
    await tester.ensureVisible(saveAndConnect);
    await tester.pump();
    await tester.tap(saveAndConnect);
    await tester.pump();
    await tester.pump();

    expect(saved, isNotNull);
    expect(
      saved!.uri,
      'mongodb://user:pass@db.example.com:27017/app?authSource=admin',
    );

    // An explicit authSource already present in a pasted URI wins.
    inputs[0].controller.text =
        'mongodb://user:pass@db.example.com:27017/app?authSource=users';
    await tester.pump();
    await tester.tap(saveAndConnect);
    await tester.pump();
    await tester.pump();
    expect(
      saved!.uri,
      'mongodb://user:pass@db.example.com:27017/app?authSource=users',
    );
  });

  testWidgets('sidebar lists databases and collections alphabetically',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final sidebar = find.byType(CompassSidebar);
    double topOf(String name) {
      final finder =
          find.descendant(of: sidebar, matching: find.text(name));
      expect(finder, findsWidgets, reason: '"$name" must be in the sidebar');
      return tester.getTopLeft(finder.first).dy;
    }

    // Databases: library before social_networks.
    expect(topOf('library'), lessThan(topOf('social_networks')));

    // Collections inside "library": books, genres, publishers.
    final books = topOf('books');
    final genres = topOf('genres');
    final publishers = topOf('publishers');
    expect(books, lessThan(genres));
    expect(genres, lessThan(publishers));
  });

  testWidgets('a view has a Show DDL tab that updates the view and copies to aggregations',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // The engine is a shared singleton; restore the seed data afterwards.
    addTearDown(mongoEngine.resetToDefaults);

    // A view over library.books.
    mongoEngine.createView('library', 'recent_books', 'books', [
      {
        r'$match': {
          'published_year': {r'$gte': 2015},
        },
      },
    ]);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // Select the view from the sidebar.
    await tester.tap(find.text('recent_books'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    // The Show DDL tab appears alongside the others.
    expect(find.text('Show DDL'), findsOneWidget);
    await tester.tap(find.text('Show DDL'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final ddl = find.byType(ShowDdlView);
    expect(ddl, findsOneWidget);

    final editor = find.descendant(of: ddl, matching: find.byType(EditableText));
    expect(editor, findsOneWidget);
    expect(
      tester.widget<EditableText>(editor).controller.text,
      contains(r'$match'),
    );

    // Editing the DDL and pressing Update View re-applies it.
    await tester.enterText(
      editor,
      '[{ "\$match": { "published_year": { "\$gte": 2020 } } }]',
    );
    await tester.pump();
    await tester.tap(find.text('Update View'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final updated = mongoEngine.getCollection('library', 'recent_books')!;
    expect(updated.pipeline!.first.toString(), contains('2020'));

    // Copy to Aggregations runs the view's DDL against its SOURCE collection
    // (library.books) and shows the resulting documents.
    await tester.tap(find.text('Copy to Aggregations'));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.byType(AggregationsView), findsOneWidget);
    expect(find.text(r'$match'), findsWidgets);
    expect(find.textContaining('docs ('), findsWidgets);
  });

  testWidgets('mobile: aggregations view fits a 320 px phone',
      (WidgetTester tester) async {
    const size = Size(320.0, 640.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(phoneFrame(
      const AggregationsView(dbName: 'library', collName: 'books'),
      size,
    ));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull,
        reason: 'the mode tabs, quick-add chips and results header must wrap');
  });

  testWidgets('mobile: schema view fits a 320 px phone',
      (WidgetTester tester) async {
    const size = Size(320.0, 640.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(phoneFrame(
      const SchemaView(dbName: 'library', collName: 'books'),
      size,
    ));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull,
        reason: 'the schema header, paths and sample-values row must wrap');
  });

  testWidgets('mobile: indexes view fits a 320 px phone',
      (WidgetTester tester) async {
    const size = Size(320.0, 640.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(phoneFrame(
      IndexesView(
        dbName: 'library',
        collName: 'books',
        indexes: [
          MongoIndex(name: '_id_', keys: {'_id': 1}, unique: true),
          MongoIndex(name: 'isbn_1', keys: {'isbn': 1}, unique: true),
          MongoIndex(name: 'publisher_id_1', keys: {'publisher_id': 1}),
        ],
        onCreateIndex: () {},
        onDropIndex: (_) {},
      ),
      size,
    ));
    await tester.pump();

    expect(tester.takeException(), isNull,
        reason: 'the Create Index button must drop below the heading');
    expect(find.text('Create Index'), findsOneWidget);
  });

  testWidgets('mobile: action sheet caps its height and scrolls on a short phone',
      (WidgetTester tester) async {
    const size = Size(320.0, 560.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CompassDensity.forWidth(
                width: size.width,
                touchDevice: true,
                child: MediaQuery(
                  data: const MediaQueryData(size: size),
                  child: CompassTheme(
                    variant: CompassThemeVariant.defaultVariant,
                    child: Stack(
                      children: [
                        CompassActionSheet(
                          isOpen: true,
                          title: 'Actions',
                          onClose: () {},
                          items: [
                            for (var i = 0; i < 20; i++)
                              CompassActionSheetItem(
                                label: 'Action $i',
                                svg: CompassSvgIcons.plus,
                                onTap: () {},
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Cancel'), findsOneWidget);
    // The first row must stay below the status bar...
    expect(tester.getTopLeft(find.text('Action 0')).dy, greaterThan(0.0));
    // ...and Cancel must stay inside the viewport.
    expect(tester.getBottomLeft(find.text('Cancel')).dy,
        lessThanOrEqualTo(size.height));

    // The list itself must scroll to the last row.
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0.0, -600.0),
    );
    await tester.pump();
    expect(tester.getTopLeft(find.text('Action 19')).dy, greaterThan(0.0));
    expect(tester.getBottomLeft(find.text('Action 19')).dy,
        lessThan(tester.getTopLeft(find.text('Cancel')).dy));
  });

  testWidgets('mobile: soft keyboard keeps the Shell prompt visible',
      (WidgetTester tester) async {
    const size = Size(360.0, 640.0);
    const keyboard = 300.0;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // On touch layouts the Shell lives in the header action sheet.
    final moreButton = find.descendant(
      of: find.byType(CompassHeader),
      matching: find.byWidgetPredicate(
        (w) => w is CompassSvg && w.svgString == CompassSvgIcons.moreVertical,
      ),
    );
    await tester.tap(moreButton.first);
    await tester.pump();
    await tester.tap(find.text('Open Shell'));
    await tester.pump();

    final terminal = find.byType(CompassTerminal);
    expect(terminal, findsOneWidget);

    // The soft keyboard covers the bottom 300 px of the viewport.
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.pump();

    expect(tester.takeException(), isNull,
        reason: 'the shell must shrink instead of overflowing');
    final prompt = find.descendant(
      of: terminal,
      matching: find.byWidgetPredicate(
        (w) => w is EditableText && !w.readOnly,
      ),
    );
    expect(prompt, findsOneWidget);
    expect(tester.widget<EditableText>(prompt).selectionColor!.a,
        greaterThanOrEqualTo(0.3),
        reason: 'Shell prompt must highlight selected text');
    expect(tester.getRect(prompt).bottom,
        lessThanOrEqualTo(size.height - keyboard + 0.001),
        reason: 'the prompt must sit above the keyboard');
  });

  testWidgets('mobile: export format cards fit a phone',
      (WidgetTester tester) async {
    const size = Size(360.0, 640.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CompassDensity.forWidth(
                width: size.width,
                touchDevice: true,
                child: MediaQuery(
                  data: const MediaQueryData(size: size),
                  child: CompassTheme(
                    variant: CompassThemeVariant.defaultVariant,
                    child: Stack(
                      children: [
                        ImportExportModal(
                          isOpen: true,
                          onClose: () {},
                          mode: ImportExportMode.export,
                          dbName: 'library',
                          collName: 'books',
                          documents: const [],
                          onImportComplete: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull,
        reason: 'the format cards must stack and wrap on a phone');
    expect(find.text('Full BSON / nested structures'), findsOneWidget);
    expect(find.text('Spreadsheet comma-separated'), findsOneWidget);

    // Cancel / Copy / Download must stay on one footer row.
    final cancelY = tester.getTopLeft(find.text('Cancel')).dy;
    expect(tester.getTopLeft(find.text('Copy')).dy, closeTo(cancelY, 0.5));
    expect(tester.getTopLeft(find.text('Download')).dy, closeTo(cancelY, 0.5));
  });

  testWidgets('export dialog offers current query vs entire collection',
      (WidgetTester tester) async {
    const size = Size(720.0, 900.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      modalHarness(
        size: size,
        touch: false,
        child: ImportExportModal(
          isOpen: true,
          onClose: () {},
          mode: ImportExportMode.export,
          dbName: 'library',
          collName: 'books',
          documents: const [],
          queryOptions: QueryFilterOptions(filter: '{"year": 2000}'),
          totalDocumentCount: 1234,
          onImportComplete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Documents to Export'), findsOneWidget);
    expect(find.text('Current query'), findsOneWidget);
    expect(find.text('Entire collection'), findsOneWidget);

    // The count for the whole collection comes from the engine's total, not
    // from the page rendered in the tab.
    expect(find.text('1234 documents'), findsOneWidget);

    // Current query is the default scope.
    expect(
      find.textContaining('Will export current query'),
      findsOneWidget,
    );

    await tester.tap(find.text('Entire collection'));
    await tester.pump();

    expect(
      find.textContaining('Will export entire collection (1234)'),
      findsOneWidget,
      reason: 'selecting whole-data mode must be reflected in the summary',
    );
  });

  testWidgets('phone export dialog stays within the viewport with scopes',
      (WidgetTester tester) async {    const size = Size(320.0, 560.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      modalHarness(
        size: size,
        touch: true,
        child: ImportExportModal(
          isOpen: true,
          onClose: () {},
          mode: ImportExportMode.export,
          dbName: 'library',
          collName: 'books',
          documents: const [],
          onImportComplete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Current query'), findsOneWidget);
    expect(find.text('Entire collection'), findsOneWidget);
    // Footer still on one row at 320 px.
    final cancelY = tester.getTopLeft(find.text('Cancel')).dy;
    expect(tester.getTopLeft(find.text('Copy')).dy, closeTo(cancelY, 0.5));
  });

  testWidgets('a successful download relabels the action "Download Again"',
      (WidgetTester tester) async {
    const size = Size(900.0, 1000.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Skip on mobile platforms: the action there is the share sheet, not
    // `getSaveLocation`. Tests run on the desktop profile.
    expect(Platform.isAndroid || Platform.isIOS, isFalse);

    // Real filesystem work in a `testWidgets` body runs inside a fake-async
    // zone and never completes, so directory setup/teardown is synchronous and
    // only the export itself runs in `runAsync`.
    final dir = Directory.systemTemp.createTempSync('rusa-download-test');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final target = File('${dir.path}/books.json');

    final previous = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = _FakeSaveDialog(target.path);
    addTearDown(() => FileSelectorPlatform.instance = previous);

    await tester.pumpWidget(
      modalHarness(
        size: size,
        touch: true,
        child: ImportExportModal(
          isOpen: true,
          onClose: () {},
          mode: ImportExportMode.export,
          dbName: 'library',
          collName: 'books',
          documents: const [],
          onImportComplete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Download Again'), findsNothing);

    // The export streams to a real file, so it has to run outside the fake
    // async zone `testWidgets` installs. Wait on the file *and* its size
    // settling rather than a fixed budget: the suite may be running its other
    // tests concurrently and a slow write must not be read as a failure.
    await tester.runAsync(() async {
      await tester.tap(find.text('Download'));
      var lastSize = -1;
      var stable = 0;
      for (var i = 0; i < 1200; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        if (!target.existsSync()) continue;
        final size = target.lengthSync();
        if (size > 0 && size == lastSize) {
          if (++stable >= 4) break;
        } else {
          stable = 0;
          lastSize = size;
        }
      }
    });
    await tester.pump();

    expect(target.existsSync(), isTrue,
        reason: 'the fake save dialog path must receive the streamed export');
    expect(find.text('Download Again'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
    expect(find.textContaining('Saved'), findsOneWidget);

    // Changing the format re-arms the plain label: the file that was just
    // written no longer matches the selected settings.
    await tester.tap(find.text('CSV'));
    await tester.pump();
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Download Again'), findsNothing);
  });

  testWidgets('mobile: connection modal footer fits a phone',
      (WidgetTester tester) async {
    const size = Size(320.0, 560.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CompassDensity.forWidth(
                width: size.width,
                touchDevice: true,
                child: MediaQuery(
                  data: const MediaQueryData(size: size),
                  child: CompassTheme(
                    variant: CompassThemeVariant.defaultVariant,
                    child: Stack(
                      children: [
                        ConnectionModal(
                          isOpen: true,
                          onClose: () {},
                          savedConnections: const [],
                          onConnect: (_) async => null,
                          onSaveConnection: (_) {},
                          onDeleteConnection: (_) {},
                          onConnectSampleData: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull,
        reason: 'the field labels and action footer must not overflow');
    expect(find.text('Connect'), findsWidgets);
    expect(find.text('Save & Connect'), findsOneWidget);
  });

  testWidgets('the desktop sidebar resizes by dragging its edge and persists the width',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'eula_accepted': true});
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final sidebar = find.byType(CompassSidebar);
    final grip = find.byType(CompassSidebarResizeHandle);
    expect(grip, findsOneWidget);
    expect(tester.getSize(sidebar).width, 256.0);

    await tester.drag(grip, const Offset(120.0, 0.0));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(tester.getSize(sidebar).width, 376.0);

    // Widths outside the supported range are clamped, not accepted.
    await tester.drag(grip, const Offset(1000.0, 0.0));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    expect(tester.getSize(sidebar).width, CompassSidebar.maxWidth);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble(AppPreferences.sidebarWidthKey),
        CompassSidebar.maxWidth);

    // A fresh launch restores the dragged width instead of the 256 px default.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);
    expect(tester.getSize(find.byType(CompassSidebar)).width,
        CompassSidebar.maxWidth);
  });

  testWidgets('mobile: the sidebar drawer has no resize grip',
      (WidgetTester tester) async {
    const size = Size(360.0, 640.0);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    expect(find.byType(CompassSidebarResizeHandle), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(CompassHeader),
        matching: find.byWidgetPredicate(
          (w) => w is CompassSvg && w.svgString == CompassSvgIcons.menu,
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    expect(find.byType(CompassSidebar), findsOneWidget);
    expect(find.byType(CompassSidebarResizeHandle), findsNothing);
    expect(tester.getSize(find.byType(CompassSidebar)).width,
        closeTo(size.width * 0.85, 0.01));
  });

  testWidgets('document values are selectable in tree, JSON and table views',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    // Tree leaf values are read-only fields, so drag/long-press selection and
    // the custom copy menu work on them.
    final treeValue = find.descendant(
      of: find.byType(DocumentTreeView),
      matching: find.byWidgetPredicate(
        (w) =>
            w is EditableText &&
            w.readOnly &&
            w.controller.text.contains('The Silent Horizon'),
      ),
    );
    expect(treeValue, findsOneWidget);
    expect(
        tester.widget<EditableText>(treeValue).contextMenuBuilder, isNotNull);

    // The read-only JSON body keeps its syntax colours and is selectable too.
    await tester.tap(find.text('JSON'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    final jsonValue = find.descendant(
      of: find.byType(DocumentJsonView),
      matching: find.byWidgetPredicate(
        (w) =>
            w is EditableText &&
            w.readOnly &&
            w.controller.text.contains('"title": "The Silent Horizon"'),
      ),
    );
    expect(jsonValue, findsOneWidget);
    expect(
        tester.widget<EditableText>(jsonValue).contextMenuBuilder, isNotNull);

    // Table cells are no longer plain, unselectable Text widgets either.
    await tester.tap(find.text('Table'));
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    final tableValue = find.descendant(
      of: find.byType(DocumentTableView),
      matching: find.byWidgetPredicate(
        (w) =>
            w is EditableText &&
            w.readOnly &&
            w.controller.text == 'The Silent Horizon',
      ),
    );
    expect(tableValue, findsOneWidget);
    expect(
        tester.widget<EditableText>(tableValue).contextMenuBuilder, isNotNull);
  });

  testWidgets('a selectable document value can be copied from the menu',
      (WidgetTester tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<String, dynamic>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CompassDensity.forWidth(
                width: 800.0,
                child: const MediaQuery(
                  data: MediaQueryData(size: Size(800.0, 600.0)),
                  child: CompassTheme(
                    variant: CompassThemeVariant.defaultVariant,
                    child: DefaultTextEditingShortcuts(
                      child: Center(
                        child: SizedBox(
                          width: 400.0,
                          child: CompassSelectableText(
                            'copy me',
                            style: TextStyle(fontSize: 14.0),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    // Open the custom menu on the read-only field. Select all first so Copy
    // is enabled, then reopen the menu and copy the whole value.
    tester.state<EditableTextState>(find.byType(EditableText)).toggleToolbar();
    await tester.pump();
    final selectAll = find.text('Select all');
    expect(selectAll, findsOneWidget, reason: 'the custom menu must be shown');
    await tester.tap(selectAll);
    await tester.pump();

    tester.state<EditableTextState>(find.byType(EditableText)).toggleToolbar();
    await tester.pump();
    final copy = find.text('Copy');
    expect(copy, findsOneWidget, reason: 'the custom menu must offer Copy');
    await tester.tap(copy);
    await tester.pump();

    expect(copied, isNotNull);
    expect(copied, 'copy me');
  });

  testWidgets('dragging across a selectable value highlights the text',
      (WidgetTester tester) async {
    // Flutter's test platform defaults to Android, where a mouse drag moves the
    // caret instead of selecting a range. Drive the desktop gesture path the
    // app actually uses on Windows/Linux/macOS.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CompassDensity.forWidth(
                width: 800.0,
                child: const MediaQuery(
                  data: MediaQueryData(size: Size(800.0, 600.0)),
                  child: CompassTheme(
                    variant: CompassThemeVariant.defaultVariant,
                    child: DefaultTextEditingShortcuts(
                      child: Center(
                        child: SizedBox(
                          width: 400.0,
                          child: CompassSelectableText(
                            'copy me please',
                            style: TextStyle(fontSize: 24.0),
                            maxLines: null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    final editable = find.byType(EditableText);
    final rect = tester.getRect(editable);
    final TextEditingController controller =
        tester.widget<EditableText>(editable).controller;

    final gesture = await tester.startGesture(
      Offset(rect.left + 4.0, rect.center.dy),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryButton,
    );
    await tester.pump();
    await gesture.moveTo(Offset(rect.right - 4.0, rect.center.dy));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(controller.selection.isCollapsed, isFalse,
        reason: 'dragging with the mouse must select a range');
    expect(controller.selection.textInside(controller.text), 'copy me please');
  });

  testWidgets('the text context menu stays compact in the overlay',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CompassDensity.forWidth(
                width: 800.0,
                child: const MediaQuery(
                  data: MediaQueryData(size: Size(800.0, 600.0)),
                  child: CompassTheme(
                    variant: CompassThemeVariant.defaultVariant,
                    child: DefaultTextEditingShortcuts(
                      child: Center(
                        child: SizedBox(
                          // Narrow on purpose: the JSON body is a multi-line
                          // field, whose bottom edge is far from the selection.
                          width: 90.0,
                          child: CompassSelectableText(
                            'copy me please',
                            style: TextStyle(fontSize: 24.0),
                            maxLines: null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    final editable = find.byType(EditableText);
    tester.state<EditableTextState>(editable)
        .selectAll(SelectionChangedCause.toolbar);
    await tester.pump();
    tester.state<EditableTextState>(editable).toggleToolbar();
    await tester.pump();

    final Rect menu = tester.getRect(find.byType(CompassTextContextMenu));
    expect(menu.width, lessThan(250.0),
        reason: 'four short rows must not stretch across the viewport');
    expect(menu.height, lessThan(160.0),
        reason: 'the menu must size to its rows, not the overlay');

    // A multi-line field's bottom-left is far from the selected text (that is
    // why the JSON view used to lose its menu). The menu must be offset to the
    // selection anchor instead of to the field edge.
    final anchors =
        tester.state<EditableTextState>(editable).contextMenuAnchors;
    final Offset fieldTopLeft = tester.getRect(editable).topLeft;
    final Offset ownOffset = find
        .ancestor(
          of: find.byType(CompassTextContextMenu),
          matching: find.byType(CompositedTransformFollower),
        )
        .evaluate()
        .map((element) => (element.widget as CompositedTransformFollower).offset)
        // Flutter's own wrapper cancels the field position with a negative
        // offset; ours is the positive one.
        .firstWhere((offset) => offset.dx >= 0.0 && offset.dy >= 0.0);
    final Offset menuTopLeft = fieldTopLeft + ownOffset;
    expect(menuTopLeft.dx, closeTo(anchors.primaryAnchor.dx - 8.0, 1.0));
    expect(menuTopLeft.dy, closeTo(anchors.primaryAnchor.dy + 4.0, 1.0));
  });

  testWidgets('table view scrolls 50 rows in a short viewport', (
    WidgetTester tester,
  ) async {
    mongoEngine.resetToDefaults();
    final docs = mongoEngine.getCollection('library', 'books')!.documents;
    expect(docs.length, 50);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CompassDensity.forWidth(
          width: 688.0,
          touchDevice: false,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(688.0, 265.0)),
            child: CompassTheme(
              variant: CompassThemeVariant.defaultVariant,
              child: SizedBox(
                width: 688.0,
                height: 265.0,
                child: DocumentTableView(
                  documents: docs,
                  onEditDocument: (_) {},
                  onDeleteDocument: (_, __) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(DocumentTableView), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsNWidgets(2),
        reason: 'one scroll view per axis');
  });

  testWidgets('sidebar search field opens the custom context menu', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1920.0, 1080.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CompassApp());
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}
    await closeConnectionPopup(tester);

    final search = find.descendant(
      of: find.byType(CompassSidebar),
      matching: find.byType(EditableText),
    );
    expect(search, findsOneWidget);
    expect(tester.widget<EditableText>(search).selectionColor!.a,
        greaterThanOrEqualTo(0.3),
        reason: 'selected search text must be visibly highlighted');
    await rightClickOn(tester, search);
    expect(find.byType(CompassTextContextMenu), findsOneWidget);
    ContextMenuController.removeAny();
    await tester.pump();
  });

  testWidgets('every query bar field opens the custom context menu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      modalHarness(
        size: const Size(1600.0, 900.0),
        touch: false,
        child: Center(
          child: SizedBox(
            width: 1500.0,
            child: CompassQueryBar(
              options: QueryFilterOptions(
                filter: "{ title: 'The Silent Horizon' }",
                project: '{ title: 1 }',
                sort: '{ year: 1 }',
              ),
              onChangeOptions: (_) {},
              onExecuteQuery: () {},
              onResetQuery: () {},
              optionsExpanded: true,
              onToggleOptions: () {},
              onOpenOverflow: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 50 && tester.takeException() != null; i++) {}

    final fields = find.descendant(
      of: find.byType(CompassQueryBar),
      matching: find.byType(EditableText),
    );
    expect(fields, findsNWidgets(5));
    for (var i = 0; i < 5; i++) {
      expect(tester.widget<EditableText>(fields.at(i)).selectionColor!.a,
          greaterThanOrEqualTo(0.3),
          reason: 'query bar field $i must highlight selected text');
      await rightClickOn(tester, fields.at(i));
      expect(find.byType(CompassTextContextMenu), findsOneWidget,
          reason: 'query bar field $i must have a context menu');
      ContextMenuController.removeAny();
      await tester.pump();
    }
  });

  testWidgets('connect modal fields open the custom context menu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      modalHarness(
        size: const Size(1600.0, 900.0),
        touch: false,
        child: ConnectionModal(
          isOpen: true,
          onClose: () {},
          savedConnections: const [],
          onConnect: (_) async => null,
          onSaveConnection: (_) {},
          onDeleteConnection: (_) {},
          onConnectSampleData: () {},
        ),
      ),
    );
    await tester.pump();

    final fields = find.descendant(
      of: find.byType(ConnectionModal),
      matching: find.byType(EditableText),
    );
    expect(fields, findsNWidgets(2),
        reason: 'URI and connection name start visible');
    for (var i = 0; i < fields.evaluate().length; i++) {
      expect(tester.widget<EditableText>(fields.at(i)).selectionColor!.a,
          greaterThanOrEqualTo(0.3),
          reason: 'connect field $i must highlight selected text');
    }
    await rightClickOn(tester, fields.first);
    expect(find.byType(CompassTextContextMenu), findsOneWidget);
    ContextMenuController.removeAny();
    await tester.pump();

    await tester.tap(find.text('Advanced Connection Options'));
    await tester.pump();
    final advancedFields = find.descendant(
      of: find.byType(ConnectionModal),
      matching: find.byType(EditableText),
    );
    expect(advancedFields.evaluate().length, greaterThan(1));
    for (var i = 0; i < advancedFields.evaluate().length; i++) {
      expect(tester.widget<EditableText>(advancedFields.at(i)).selectionColor!.a,
          greaterThanOrEqualTo(0.3),
          reason: 'advanced connect field $i must highlight selected text');
      await rightClickOn(tester, advancedFields.at(i));
      expect(find.byType(CompassTextContextMenu), findsOneWidget,
          reason: 'connect field $i must have a context menu');
      ContextMenuController.removeAny();
      await tester.pump();
    }
  });
}

/// A [FileSelectorPlatform] whose save dialog always returns [path].
///
/// The export dialog calls the top-level `getSaveLocation`, which forwards to
/// the platform instance, so overriding it lets the download-wording test run
/// the real export pipeline (streaming into the file) without a native dialog.
class _FakeSaveDialog extends FileSelectorPlatform {
  final String path;
  _FakeSaveDialog(this.path);

  @override
  Future<String?> getSavePath({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? suggestedName,
    String? confirmButtonText,
  }) async =>
      path;
}
