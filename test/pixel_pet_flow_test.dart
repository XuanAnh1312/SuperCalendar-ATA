import 'package:flutter/material.dart';
import 'package:flutter_application/core/data/document_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application/app/theme/app_theme_data.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/core/widgets/pixel_pet.dart';
import 'package:flutter_application/features/dashboard/presentation/widgets/home_widgets.dart';
import 'package:flutter_application/features/vip/presentation/screens/template_studio_screen.dart';
class TestStore implements DocumentStore {
  final tables = <String, Map<String, Map<String, dynamic>>>{};

  @override
  Future<List<Map<String, dynamic>>> readAll(String collection) async =>
      [...?tables[collection]?.values];

  @override
  Future<void> put(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    (tables[collection] ??= {})[id] = data;
  }

  @override
  Future<void> delete(String collection, String id) async {
    tables[collection]?.remove(id);
  }

  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('select pixel cat, position, apply and display on just one Home card', (tester) async {
    final store = TestStore();
    final app = AppState(store: store);
    app.account.setVip(true);
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget frame(Widget child) => AppScope(state: app, child: MaterialApp(home: child));
    await tester.pumpWidget(frame(const TemplateStudioScreen()));
    await tester.tap(find.text('Styles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Widget'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('cat orange'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('In the corner'));
    await tester.tap(find.text('In the corner'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SAVE & APPLY'));
    await tester.tap(find.text('SAVE & APPLY'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & apply').last);
    await tester.pumpAndSettle();
    expect(app.selectedTheme.petType, 'cat_orange');
    final restored = AppThemeData.fromJson(app.selectedTheme.toJson());
    expect(restored.petPlacement, 'corner');
    expect(restored.petWidget, 'todo');
    await tester.pumpWidget(frame(Scaffold(body: ListView(children:[HomeWidgetGrid(layout: app.layouts.home)]))));
    await tester.pumpAndSettle();
    expect(find.byType(PixelPet), findsOneWidget);
    expect(tester.widget<Image>(find.descendant(of:find.byType(PixelPet),matching:find.byType(Image))).image, const AssetImage('assets/pets/cat_orange.png'));
    expect(tester.takeException(), isNull);
  });
}
