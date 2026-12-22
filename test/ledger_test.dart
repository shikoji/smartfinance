import 'package:flutter_test/flutter_test.dart';
import 'package:smartfinance/ledger.dart';

void main() {
  final now = DateTime(2026, 1, 25);
  final base = migrate({'initialBalance': 200}, now);
  Ledger calc(List<RecordData> rows) =>
      Ledger([...base, ...rows], now, DateTime(2026, 3));
  test('centavos e formato', () {
    expect(cents('1.234,05'), 123405);
    expect(cents('-0,01'), -1);
    expect(money(-123405), '-R\$ 1.234,05');
    expect(() => cents('0,001'), throwsA(isA<String>()));
  });
  test('migração preserva caixinha, nota, saldo e lançamento futuro', () {
    final rows = migrate({
      'initialBalance': 100.01,
      'notesByMonth': {'2026-01': 'nota'},
      'goals': [
        {
          'id': '1',
          'name': 'A',
          'saved': 10,
          'target': 50,
          'deadline': '2027-04-01',
        },
      ],
      'transactions': [
        {'id': '1', 'amount': 10, 'tag': 'meta', 'date': '2026-01-01'},
        {'id': '2', 'date': '2026-01-30', 'amount': 15, 'isIncome': true},
      ],
    }, now);
    final l = Ledger(rows, now, now);
    expect(l.available(), 9001);
    expect(l.available('2026-01-31', true), 10501);
    expect(l.worth(l.today), 10001);
    expect(l.total('2026', false), 0);
    expect(l.profile['notes']['2026-01'], 'nota');
    expect(l.reserved(), 1000);
  });
  test('transferência e resgate não afetam patrimônio ou receita', () {
    final l = calc([
      {'type': 'Meta', 'id': 'g'},
      {
        'type': 'Transferência',
        'date': '2026-01-10',
        'paid': '2026-01-10',
        'from': 'base',
        'to': 'g',
        'v': 1000,
      },
      {
        'type': 'Transferência',
        'date': '2026-01-11',
        'paid': '2026-01-11',
        'from': 'g',
        'to': 'base',
        'v': 300,
      },
    ]);
    expect(l.available(), 19300);
    expect(l.reserved(), 700);
    expect(l.total('2026', true), 0);
    expect(l.worth(l.today), 20000);
  });
  test('parcelas no fechamento, pagamento e limite', () {
    final c = {
      'type': 'Cartão',
      'id': 'c',
      'v': 50000,
      'date': '2026-01-01',
      'close': 25,
      'due': 4,
    };
    final parts = purchase(c, 'a', 'Livro', 'Lazer', 1001, now, 3);
    expect(parts.first['bill'], '2026-03-04');
    expect(sum(parts), 1001);
    final before = calc([c, ...parts]);
    expect(before.available('2026-03-31', true), 19666);
    final l = calc([
      c,
      ...parts,
      {
        'type': 'Fatura',
        'bill': '2026-03-04',
        'date': '2026-03-04',
        'paid': iso(now),
        'v': 334,
        'from': 'base',
        'to': 'c',
      },
    ]);
    expect(l.balance(c), 49333);
    expect(l.total('2026', false), 1001);
    expect(l.available(), 19666);
    expect(l.worth(l.today), 18999);
    expect(l.entries.where((e) => e['paid'] == null).length, 2);
  });
  test('recorrência não recria exclusão e respeita fevereiro', () {
    final l = calc([
      {
        'type': 'Mensal',
        'id': 'm',
        'date': '2026-01-31',
        'active': true,
        'income': false,
        'v': 20,
        'day': 31,
        'from': 'base',
      },
      {'type': 'removed', 'key': 'm-2026-01'},
      {
        'type': 'Despesa',
        'key': 'm-2026-03',
        'date': '2026-03-31',
        'from': 'base',
        'v': 20,
      },
    ]);
    expect(l.entries.length, 3);
    expect(l.entries.last['date'], '2026-02-28');
    expect(status(l.entries.last, '2026-03-01'), 'Atrasado');
    expect(l.available('2026-03-31', true), 19960);
  });
  test('CSV protege fórmula e aspas', () {
    expect(
      csv([
        {'name': '=a"b', 'v': 100},
      ]),
      contains("""'=a""b"""),
    );
  });
}
