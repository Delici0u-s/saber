import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Closing a note right after a change still saves its preview (shown in
/// Recent), and files are never seen half written.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();
  setupMockPathProvider();
  setupMockPrinting();
  // Closing the editor leaves fullscreen.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        (_) async => null,
      );

  const folder = '/save_on_close_test';

  test('files are written whole, leaving nothing behind', () async {
    await FileManager.init(shouldWatchRootDirectory: false);
    const path = '$folder/whole.txt';
    for (final content in [
      List.filled(100000, 1),
      [2, 3],
    ]) {
      await FileManager.writeFile(path, content, awaitWrite: true);
      expect(await FileManager.readFile(path), content);
    }
    final directory = FileManager.getFile(path).parent;
    expect(
      [for (final entity in directory.listSync()) entity.path.split('/').last],
      ['whole.txt'],
    );
  });

  testGoldens('closing a note while it saves still writes its preview', (
    tester,
  ) async {
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    stows.editorFingerDrawing.value = true;
    const notePath = '$folder/note';
    final preview = FileManager.getFile('$notePath${Editor.extension}.p');

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.flathub.device,
          home: Editor(path: notePath),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<EditorState>(find.byType(Editor));
    state.currentTool = Pen.currentPen;
    final page = state.coreInfo.pages.first;

    // A change, then the note is saved and closed straight away.
    final from = page.renderBox!.localToGlobal(const Offset(100, 100));
    await tester.dragFrom(from, const Offset(200, 100));
    await tester.pump();
    expect(preview.existsSync(), isFalse);
    var saved = false;
    state.saveToFile().whenComplete(() => saved = true);
    await tester.pumpWidget(const SizedBox());
    // Closing waits for that save, preview and all.
    for (var i = 0; i < 100 && !(saved && preview.existsSync()); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(preview.existsSync(), isTrue, reason: 'the preview was written');
    expect(preview.lengthSync(), greaterThan(0));
    expect(FileManager.doesFileExist('$notePath${Editor.extension}'), isTrue);
  });

  tearDownAll(() async {
    final directory = Directory('${FileManager.documentsDirectory}$folder');
    if (directory.existsSync()) await directory.delete(recursive: true);
  });
}
