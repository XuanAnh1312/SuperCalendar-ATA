import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:flutter_application/app/theme/app_theme_data.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/features/dashboard/presentation/widgets/home_widgets.dart';
import 'package:flutter_application/features/vip/presentation/screens/template_studio_screen.dart';
import 'pixel_pet_flow_test.dart' show TestStore;

class _Gallery extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async {
    expect(source, ImageSource.gallery);
    return XFile.fromData(File('assets/pets/cat_orange.png').readAsBytesSync(), mimeType: 'image/png', name: 'background.png');
  }
}

void main() {
  testWidgets('gallery photo and selected vertical layout survive applying a template', (tester) async {
    final original = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = _Gallery();
    addTearDown(() => ImagePickerPlatform.instance = original);
    final app = AppState(store: TestStore());
    app.account.setVip(true);
    Widget page(Widget child) => AppScope(state: app, child: MaterialApp(home: child));
    await tester.pumpWidget(page(const TemplateStudioScreen()));
    await tester.tap(find.text('Styles'));
    await tester.pumpAndSettle();
    for (final label in ['Chia đôi', 'Xếp dọc', 'Own photo']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
        if (label == 'Own photo') {
          for (var i = 0; i < 100 && find.byType(ClipRRect).evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        }
      });
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(find.text('SAVE & APPLY'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('SAVE & APPLY'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & apply').last);
    await tester.pumpAndSettle();
    final restored = AppThemeData.fromJson(app.selectedTheme.toJson());
    expect(restored.backgroundPhoto, startsWith('data:image/png;base64,'));
    expect(restored.homeColumns, 1);
    await tester.pumpWidget(page(Scaffold(body: ListView(children: [HomeWidgetGrid(layout: app.layouts.home)]))));
    await tester.pumpAndSettle();
    Rect? previous;
    for (final type in [TodoWidget, WeekWidget, QuickNoteWidget, MonthSnapshotWidget, HabitsWidget, GoalsWidget]) {
      final rect = tester.getRect(find.byType(type));
      if (previous != null) {
        expect(rect.left, previous.left);
        expect(rect.width, previous.width);
        expect(rect.top, greaterThan(previous.bottom));
      }
      previous = rect;
    }
    expect(tester.takeException(), isNull);
  });
}
