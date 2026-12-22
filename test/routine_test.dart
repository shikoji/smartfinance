import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartfinance/home.dart';
import 'package:smartfinance/ledger.dart';
import 'package:smartfinance/main.dart' show financeTheme;
import 'home_test.dart' show MemoryStore;

void main() {
  for (final w in [360.0, 1280.0]) {
    testWidgets('Salário, meta e crédito pela página inicial em $w', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 850);
      addTearDown(t.view.reset);
      final store = MemoryStore();
      final now = DateTime.now();
      store.records.add({
        'id': 'card',
        'type': 'Cartão',
        'name': 'Meu cartão',
        'v': 500000,
        'close': 15,
        'due': 23,
        'date': iso(now),
      });
      await t.pumpWidget(
        MaterialApp(
          theme: financeTheme(w == 360),
          home: Home(store: store, toggle: () {}),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String name) async {
        final f = find.text(name);
        if (f.evaluate().isEmpty) {
          await t.dragUntilVisible(
            f,
            find.byType(ListView).first,
            const Offset(0, -200),
          );
        }
        await t.ensureVisible(f.last);
        await t.pumpAndSettle();
        await t.tap(f.last);
        await t.pumpAndSettle();
      }

      await tap('Configurar salário');
      await t.enterText(find.byType(TextFormField).first, '2100');
      await tap('Escolher próximo pagamento');
      await tap('OK');
      await t.enterText(find.byType(TextFormField).last, '150');
      await tap('Salvar');
      expect(store.records.last['salary'], true);
      expect(
        store.records.firstWhere((r) => r['id'] == 'profile')['savingGoal'],
        15000,
      );
      await t.drag(find.byType(ListView).first, const Offset(0, 2400));
      await t.pumpAndSettle();
      expect(find.text('R\$ 350,00'), findsWidgets);
      await tap('Despesa');
      await t.enterText(find.byType(TextFormField).first, '21,33');
      await t.enterText(find.byType(TextFormField).at(1), 'Farmácia');
      await tap('Crédito');
      await t.enterText(find.byType(TextFormField).last, '2');
      await tap('Salvar');
      expect(sum(store.records.where((r) => r['type'] == 'Compra')), 2133);
      await tap('Pagamento');
      await tap('Crédito');
      expect(find.text('Farmácia · 1/2'), findsWidgets);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
