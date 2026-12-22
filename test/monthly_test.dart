import 'package:flutter_test/flutter_test.dart';
import 'package:smartfinance/ledger.dart';
import 'package:smartfinance/monthly.dart';

void main() {
  final now = DateTime(2026, 2, 24);
  Monthly summary(List<RecordData> extra, {int target = 0, DateTime? clock}) {
    final date = clock ?? now;
    final rows = migrate({'initialBalance': 1000}, date);
    rows.first['savingGoal'] = target;
    return Monthly(Ledger([...rows, ...extra], date, date), date);
  }

  final salary = {
    'type': 'Mensal',
    'salary': true,
    'income': true,
    'name': 'Salário',
    'from': 'base',
    'v': 320000,
    'date': '2026-02-27',
    'day': 27,
    'id': 's',
    'active': true,
    'cat': 'Salário',
  };
  final card = {
    'type': 'Cartão',
    'id': 'c',
    'date': '2026-02-01',
    'v': 300000,
    'close': 20,
    'due': 28,
  };
  test('salário previsto não é dinheiro em caixa e só entra uma vez', () {
    final m = summary([
      salary,
      {'type': 'Despesa', 'date': '2026-01-15', 'from': 'base', 'v': 12500},
      {'type': 'Despesa', 'date': '2026-03-01', 'from': 'base', 'v': 900},
    ]);
    expect(m.free, 87500);
    expect(m.days, 5);
    expect(m.daily, 17500);
    expect(m.book.available(m.end, true), 407500);
    final paid = {...m.open.last, 'paid': m.book.today};
    final after = summary([salary, paid]);
    expect(after.income, 320000);
    expect(after.free, 420000);
    expect(after.book.available(m.end, true), 420000);
  });
  test(
    'pagar fatura não desconta duas vezes e a parcela futura fica separada',
    () {
      final purchases = purchase(
        card,
        'buy',
        'Mercado',
        'Casa',
        10001,
        DateTime(2026, 2, 18),
        2,
      );
      final m = summary([card, ...purchases]);
      expect(m.free, 94999);
      expect(m.expense, 10001);
      expect(m.nextBills, 5000);
      expect(m.byMethod.single.key, 'Crédito');
      final paid = summary([
        card,
        ...purchases,
        {...m.open.single, 'paid': m.book.today},
      ]);
      expect(paid.free, m.free);
      expect(paid.expense, m.expense);
      expect(paid.bills, 0);
    },
  );
  test(
    'meta mensal desconta somente o que falta guardar e exclui a reserva',
    () {
      RecordData transfer(String from, String to, int v) => {
        'type': 'Transferência',
        'from': from,
        'to': to,
        'date': iso(now),
        'paid': iso(now),
        'v': v,
      };
      final m = summary([
        {'type': 'Meta', 'id': 'g'},
        {'type': 'Reserva', 'id': 'r', 'date': iso(now), 'v': 12000},
        transfer('base', 'g', 15000),
        transfer('g', 'base', 5000),
        transfer('base', 'r', 7000),
      ], target: 20000);
      expect(m.saved, 17000);
      expect(m.remainingGoal, 3000);
      expect(m.free, 80000);
      expect(m.expense, 0);
    },
  );
  test('último dia, centavos, falta de saldo', () {
    final last = DateTime(2028, 2, 29);
    final m = summary([], target: 100001, clock: last);
    expect(m.days, 1);
    expect(m.daily, 0);
    expect(m.free, -1);
    expect(cents('19.90'), 1990);
  });
  test(
    'categorias ordenadas, métodos antigos e comparação de períodos equivalentes',
    () {
      RecordData cost(String cat, int v, String d) => {
        'type': 'Despesa',
        'cat': cat,
        'v': v,
        'date': d,
        'paid': d,
        'from': 'base',
      };
      final m = summary([
        cost('Mercado', 100, '2026-01-11'),
        cost('Mercado', 300, '2026-01-31'),
        cost('Mercado', 250, '2026-02-01'),
        {...cost('Transporte', 90, '2026-02-01'), 'method': 'Pix'},
      ]);
      expect(m.byCategory.first.key, 'Mercado');
      expect(m.byMethod.last.value, 90);
      expect(m.byMethod.first.key, 'Não informado');
      expect(m.insights(money).first, contains('240%'));
      expect(m.insights(money).last, contains('1,50'));
    },
  );
}
