import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application/app/theme/app_text.dart';
import 'package:flutter_application/app/theme/app_theme_data.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/features/dashboard/presentation/widgets/home_widgets.dart';
import 'package:flutter_application/features/dashboard/presentation/widgets/widget_grid.dart';
import 'package:flutter_application/features/vip/presentation/screens/template_studio_screen.dart';

import 'pixel_pet_flow_test.dart' show TestStore;

class _FontPicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    expect(allowedExtensions, ['ttf', 'otf']);
    final bytes = File('assets/fonts/Inter.ttf').readAsBytesSync();
    return FilePickerResult([
      PlatformFile(name: 'MyFont.ttf', size: bytes.length, bytes: bytes),
    ]);
  }
}

void main() {
  testWidgets(
    'import font, set a custom widget color, apply, publish and reopen preset',
    (tester) async {
      FilePicker.platform = _FontPicker();
      final store = TestStore();
      final app = AppState(store: store);
      app.account.setVip(true);
      tester.view.physicalSize = const Size(420, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> tap(String label) async {
        final button = find.text(label).first;
        if (button.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            button,
            220,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        AppScope(
          state: app,
          child: const MaterialApp(home: TemplateStudioScreen()),
        ),
      );
      await tap('Styles');
      await tester.ensureVisible(find.text('Import font from device'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Import font from device'));
        for (var i = 0; i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
          if (find.text('MyFont.ttf').evaluate().isNotEmpty) break;
        }
      });
      expect(find.text('MyFont.ttf'), findsOneWidget);
      await tap('Widget');
      final picker = find.byKey(const ValueKey('custom-color-todo'));
      await tester.ensureVisible(picker);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'AACCEE');
      await tap('Apply');
      await tester.scrollUntilVisible(
        find.text('Save').first,
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tap('Save');
      await tap('Save template');
      expect(app.selectedTheme.font, isNull);
      expect(
        app.templates.createdBy(app.user.id).single.themeData.font!.name,
        'MyFont.ttf',
      );
      await tap('Edit');
      await tap('Styles');
      await tap('UI elements');
      await tap('Chia đôi');
      await tap('SAVE & APPLY');
      await tap('Save & apply');
      final theme = app.selectedTheme;
      expect(theme.widgetColors['todo'], 0xffaaccee);
      expect(AppText.family, theme.font!.family);
      expect(AppText.family, startsWith('StudioFont'));
      await tap('Publish');
      await tap('Unpublish');
      await tap('Edit');
      expect(
        tester
            .widget<CardTint>(
              find
                  .ancestor(
                    of: find.byType(TodoWidget).first,
                    matching: find.byType(CardTint),
                  )
                  .first,
            )
            .color,
        const Color(0xffaaccee),
      );
      final todo = tester.getRect(find.byType(TodoWidget).first);
      final week = tester.getRect(find.byType(WeekWidget).first);
      expect(week.left, greaterThanOrEqualTo(todo.right));
      await tap('Styles');
      await tap('Widget');
      final reset = find.byKey(const ValueKey('reset-color-todo'));
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CardTint>(
              find
                  .ancestor(
                    of: find.byType(TodoWidget).first,
                    matching: find.byType(CardTint),
                  )
                  .first,
            )
            .color,
        isNull,
      );
      expect(app.selectedTheme.widgetColors['todo'], 0xffaaccee);
      await app.flush();
      final fresh = AppState(store: store);
      await fresh.templates.load();
      final saved = fresh.templates.theme(theme.id);
      expect(saved.font!.data, theme.font!.data);
      expect(saved.widgetColors, theme.widgetColors);
      expect(studioWidgetColor(5), isNotNull);
      expect(tester.takeException(), isNull);
      AppTheme.apply(builtInThemes.first);
    },
  );
}
