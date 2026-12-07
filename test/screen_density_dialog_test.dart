import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/components/settings/screen_density_dialog.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/screen_density.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/home/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();

  const dpi = 160.0;
  setUp(() => stows.screenDpi.value = dpi);
  tearDown(() => stows.screenDpi.value = stows.screenDpi.defaultValue);

  Future<void> open(WidgetTester tester, Size window) async {
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => const ScreenDensityDialog(),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Rect ruler(WidgetTester tester) => tester.getRect(find.byType(MmRuler));

  for (final window in const [Size(320, 640), Size(1600, 900)]) {
    testWidgets('a ruler of whole cm that fits, at ${window.width} wide', (
      tester,
    ) async {
      await open(tester, window);
      const pixelsPerMm = dpi / ScreenDensity.mmPerInch;
      final rect = ruler(tester);
      final lengthMm = rect.width / pixelsPerMm;
      expect(lengthMm % ScreenDensityDialog.lengthStepMm, closeTo(0, 1e-6));
      expect(lengthMm, lessThanOrEqualTo(ScreenDensityDialog.maxLengthMm));
      expect(rect.right, lessThanOrEqualTo(window.width));
      // The measured field starts at the line's length.
      expect(find.text(formatNumber(lengthMm, 2)), findsOneWidget);
    });
  }

  testWidgets('a measured length sets the density', (tester) async {
    await open(tester, const Size(1600, 900));
    const pixelsPerMm = dpi / ScreenDensity.mmPerInch;
    final lengthMm = ruler(tester).width / pixelsPerMm;
    // The line measures 2 % longer than it should: fewer pixels per mm.
    final measured = lengthMm * 1.02;
    await tester.enterText(
      find.descendant(
        of: find.byType(NumberField),
        matching: find.byType(TextField),
      ),
      formatNumber(measured, 2),
    );
    await tester.pump();
    await tester.tap(find.text(t.common.done));
    await tester.pumpAndSettle();
    expect(stows.screenDpi.value, closeTo(dpi / 1.02, 0.05));
  });

  testWidgets('the slider scales the ruler', (tester) async {
    await open(tester, const Size(1600, 900));
    final before = ruler(tester).width;
    await tester.drag(find.byType(Slider), const Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(ruler(tester).width, lessThan(before));
    await tester.tap(find.text(t.common.done));
    await tester.pumpAndSettle();
    expect(stows.screenDpi.value, lessThan(dpi));

    // Cancel keeps it.
    final saved = stows.screenDpi.value;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider), const Offset(40, 0));
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(stows.screenDpi.value, saved);
  });

  testWidgets('settings keep a measured density, shown as a choice', (
    tester,
  ) async {
    stows.screenDpi.value = 163.4;
    await tester.pumpWidget(
      TranslationProvider(child: const MaterialApp(home: SettingsPage())),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text(t.settings.prefLabels.screenDpi),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(stows.screenDpi.value, 163.4);
    expect(find.text('163.4'), findsWidgets);
    // Another measured one replaces it.
    stows.screenDpi.value = 158.2;
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(t.settings.prefLabels.screenDpi));
    await tester.pumpAndSettle();
    expect(stows.screenDpi.value, 158.2);
    expect(find.text('158.2'), findsWidgets);
    expect(find.text('163.4'), findsNothing);
  });
}
