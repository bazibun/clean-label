import 'package:clean_label/app.dart';
import 'package:clean_label/models/barcode_product.dart';
import 'package:clean_label/models/scan.dart';
import 'package:clean_label/services/barcode/barcode_lookup_service.dart';
import 'package:clean_label/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppState> pumpApp(
    WidgetTester tester, {
    Size size = const Size(600, 1000),
    BarcodeLookupService? barcodeService,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AppState state = await createTestState();
    await tester.pumpWidget(
      CleanLabelApp(
        state: state,
        ocr: FakeOcr(),
        barcodeService: barcodeService,
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  Future<void> openTab(WidgetTester tester, String id) async {
    await tester.tap(find.byKey(ValueKey<String>('tab-$id')));
    await tester.pumpAndSettle();
  }

  testWidgets('оболочка переключает четыре раздела', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Чистая этикетка').hitTestable(), findsOneWidget);
    expect(find.text('Попробовать на примере').hitTestable(), findsOneWidget);

    await openTab(tester, 'catalog');
    expect(find.text('Каталог добавок').hitTestable(), findsOneWidget);

    await openTab(tester, 'history');
    expect(
      find.text('Сохранённые проверки состава').hitTestable(),
      findsOneWidget,
    );

    await openTab(tester, 'methodology');
    expect(find.textContaining('e^(−S/16)').hitTestable(), findsOneWidget);

    await openTab(tester, 'home');
    expect(find.text('Чистая этикетка').hitTestable(), findsOneWidget);
  });

  testWidgets('на широком экране показывает боковую навигацию', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, size: const Size(1200, 900));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('Каталог').hitTestable());
    await tester.pumpAndSettle();

    expect(find.text('Каталог добавок').hitTestable(), findsOneWidget);
  });

  testWidgets('демо-состав открывает результат и методику', (
    WidgetTester tester,
  ) async {
    final AppState state = await pumpApp(tester);

    final Finder demo = find.text('Газировка «Цитрус»');
    await tester.ensureVisible(demo);
    await tester.pumpAndSettle();
    await tester.tap(demo);
    await tester.pumpAndSettle();

    expect(find.text('Результат проверки'), findsOneWidget);
    expect(find.text('Индекс риска состава'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('E102'),
      240,
      scrollable: find.byType(Scrollable).hitTestable().last,
    );
    expect(find.text('E102'), findsOneWidget);
    expect(state.history, hasLength(1));

    await tester.tap(find.byTooltip('Как мы считаем риск'));
    await tester.pumpAndSettle();

    expect(find.text('Методика оценки'), findsOneWidget);
    expect(find.textContaining('e^(−S/16)'), findsOneWidget);
  });

  testWidgets('текст состава можно ввести вручную', (
    WidgetTester tester,
  ) async {
    final AppState state = await pumpApp(tester);

    await tester.tap(find.byTooltip('Вставить текст'));
    await tester.pumpAndSettle();

    expect(find.text('Вставьте текст состава'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).last,
      'Состав: сахар, Е102, Е211, Е621',
    );
    await tester.tap(find.text('Оценить состав'));
    await tester.pumpAndSettle();

    expect(find.text('Результат проверки'), findsOneWidget);
    expect(state.history, hasLength(1));
    expect(
      state.history.single.codes,
      containsAll(<String>['E102', 'E211', 'E621']),
    );
  });

  testWidgets('проверка попадает в историю', (WidgetTester tester) async {
    await pumpApp(tester);

    final Finder demo = find.text('Сосиски «Домашние»');
    await tester.ensureVisible(demo);
    await tester.pumpAndSettle();
    await tester.tap(demo);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    await openTab(tester, 'history');
    expect(
      find.text('Сохранённые проверки состава').hitTestable(),
      findsOneWidget,
    );
    expect(
      find.textContaining('фиксатор окраски').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('каталог ищет добавку и открывает карточку', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'catalog');

    final Finder search = find.byType(TextField).hitTestable();
    await tester.enterText(search, 'тартразин');
    await tester.pumpAndSettle();

    expect(find.text('Тартразин').hitTestable(), findsOneWidget);
    expect(find.text('E102').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Тартразин').hitTestable());
    await tester.pumpAndSettle();

    expect(find.text('E102'), findsWidgets);
    expect(find.text('Возможные эффекты'), findsOneWidget);
    expect(find.text('Допустимое суточное потребление'), findsOneWidget);
  });

  testWidgets('методика предлагает перейти к проверке', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'methodology');

    expect(find.text('Баллы за добавку').hitTestable(), findsOneWidget);

    final Finder startScan = find.text('Проверить состав');
    await tester.scrollUntilVisible(
      startScan,
      300,
      scrollable: find.byType(Scrollable).hitTestable().last,
    );
    await tester.tap(startScan);
    await tester.pumpAndSettle();

    expect(find.text('Чистая этикетка').hitTestable(), findsOneWidget);
  });

  testWidgets('результат из истории восстанавливает оценку', (
    WidgetTester tester,
  ) async {
    final AppState state = await pumpApp(tester);

    final HealthReport report = state.analyze('Е102, Е211');
    await state.record(
      report: report,
      text: 'Е102, Е211',
      source: ScanSource.text,
    );
    await tester.pumpAndSettle();

    await openTab(tester, 'history');
    await tester.tap(find.textContaining('Е102, Е211').hitTestable());
    await tester.pumpAndSettle();

    expect(find.text('Результат проверки'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('E211'),
      240,
      scrollable: find.byType(Scrollable).hitTestable().last,
    );
    expect(find.text('E211'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Сохранённый текст'),
      240,
      scrollable: find.byType(Scrollable).hitTestable().last,
    );
    expect(find.text('Сохранённый текст'), findsOneWidget);
  });

  testWidgets('штрихкод подтягивает состав из Open Food Facts', (
    WidgetTester tester,
  ) async {
    const BarcodeProduct product = BarcodeProduct(
      barcode: '5449000000996',
      name: 'Coca-Cola Original',
      brand: 'Coca-Cola',
      ingredients:
          'очищенная вода, сахар, краситель, '
          'регулятор кислотности, кофеин',
      additiveCodes: <String>['E150d', 'E338'],
    );
    final AppState state = await pumpApp(
      tester,
      barcodeService: FakeBarcodeService(const BarcodeFound(product)),
    );

    await tester.tap(find.text('Проверить по штрихкоду'));
    await tester.pumpAndSettle();
    expect(find.text('Проверка по штрихкоду'), findsOneWidget);

    await tester.tap(find.text('Ввести код вручную'));
    await tester.pumpAndSettle();
    expect(find.text('Введите штрихкод'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '5449000000996');
    await tester.tap(find.text('Найти состав'));
    await tester.pumpAndSettle();

    expect(find.text('Результат проверки'), findsOneWidget);
    expect(find.text('Coca-Cola Original'), findsOneWidget);
    expect(find.textContaining('Open Food Facts'), findsWidgets);
    expect(state.history, hasLength(1));
    expect(state.history.single.barcode, '5449000000996');
    expect(state.history.single.productName, 'Coca-Cola Original');
    expect(state.history.single.codes, containsAll(<String>['E150d', 'E338']));
  });

  testWidgets('ненайденный штрихкод предлагает фото или ручной ввод', (
    WidgetTester tester,
  ) async {
    final AppState state = await pumpApp(
      tester,
      barcodeService: FakeBarcodeService(
        const BarcodeNotFound('4600000000000'),
      ),
    );

    await tester.tap(find.text('Проверить по штрихкоду'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ввести код вручную'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '123');
    await tester.tap(find.text('Найти состав'));
    await tester.pumpAndSettle();
    expect(find.text('Введите от 8 до 14 цифр.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '4600000000000');
    await tester.tap(find.text('Найти состав'));
    await tester.pumpAndSettle();

    expect(find.text('Товар не найден'), findsOneWidget);
    expect(find.text('Сфотографировать этикетку'), findsOneWidget);
    expect(find.text('Ввести состав вручную'), findsOneWidget);
    expect(state.history, isEmpty);

    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.text('Проверить по штрихкоду'), findsOneWidget);
  });
}
