import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartfinance/home.dart';
import 'package:smartfinance/store.dart';
import 'package:smartfinance/ledger.dart';

class MemoryStore extends Store {
  MemoryStore() : super('test');
  final updates = StreamController<(List<RecordData>, int)>();
  final records = migrate({'initialBalance': 500}, DateTime.now());
  int rev = 0;
  @override
  String id() => 'id$rev';
  @override
  Stream<(List<RecordData>, int)> watch() {
    updates.add((records, rev));
    return updates.stream;
  }

  @override
  Future<void> save(int revision, List<RecordData> changes) async {
    expect(revision, rev);
    for (final r in changes) {
      records.removeWhere((a) => a['id'] == r['id']);
      records.add(r);
    }
    updates.add((records, ++rev));
  }
}

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('Navegação e cadastro em $width', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 850);
      addTearDown(t.view.reset);
      final store = MemoryStore();
      await t.pumpWidget(
        MaterialApp(
          home: Home(store: store, toggle: () {}),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String name) async {
        final f = find.text(name).last;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      expect(find.text('R\$ 500,00'), findsWidgets);
      await tap('Despesa');
      await t.enterText(find.byType(TextFormField).first, '10,21');
      await t.enterText(find.byType(TextFormField).at(1), 'Mercado');
      await tap('Salvar');
      expect(store.records.last['v'], 1021);
      await t.drag(find.byType(ListView).first, const Offset(0, 800));
      await t.pumpAndSettle();
      expect(find.text('R\$ 489,79'), findsWidgets);
      for (final s in sections.skip(1)) {
        if (width < 900 && sections.indexOf(s) > 2) {
          await tap('Mais');
        }
        await tap(s);
        Future<void> form(String label, List<String> values) async {
          await tap(label);
          for (int i = 0; i < values.length; i++) {
            await t.enterText(
              find
                  .descendant(
                    of: find.byType(AlertDialog),
                    matching: find.byType(TextFormField),
                  )
                  .at(i),
              values[i],
            );
          }
          await tap('Salvar');
          expect(find.byType(AlertDialog), findsNothing);
        }

        if (s == 'Extrato') {
          await form('Categoria', ['Cursos']);
          await form('Receita', ['Serviço', '100']);
          await t.dragUntilVisible(
            find.text("Serviço"),
            find.byType(ListView).first,
            const Offset(0, -140),
          );
          await t.pumpAndSettle();
          await form('Serviço', ['Serviço editado', '120']);
          expect(store.records.last['v'], 12000);
        }
        if (s == 'Contas') {
          await form('Carteira', ['Bolso', '10']);
          await form('Transferência', ['5']);
          expect(store.records.last['type'], 'Transferência');
        }
        if (s == 'Planejamento') {
          await form('Fixa ou assinatura', ['Internet', '90']);
          await form('Anotação', ['Revisar']);
          await tap('Simular compra');
          await t.enterText(find.byType(TextFormField).last, '100');
          await tap('Simular');
          expect(find.textContaining('Saldo após'), findsOneWidget);
          await tap('Cancelar');
        }
        if (s == 'Cartões') {
          await form('Cartão', ['Crédito', '1000', '25', '10']);
          await form('Adicionar compra', ['Café', '15,02', '2']);
          expect(store.records.last['v'], 751);
          await t.tap(find.byType(ExpansionTile).first);
          await t.pumpAndSettle();
          await tap('Pagar fatura');
          await tap('Pagar');
          expect(store.records.last['type'], 'Fatura');
        }
        if (s == 'Caixinhas') {
          await form('Meta', ['Viagem', '200']);
          await form('Depositar', ['100']);
          await form('Retirar', ['10']);
          final now = DateTime.now();
          expect(Ledger(store.records, now, now).boxes(), 9000);
        }
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox.shrink());
      unawaited(store.updates.close());
    });
  }
}
