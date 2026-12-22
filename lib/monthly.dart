import 'dart:math';
import 'ledger.dart';

/// Valores disponíveis hoje e compromissos ainda em aberto.
/// O salário previsto só entra no saldo após confirmação.
class Monthly {
  final Ledger book;
  final DateTime month;
  Monthly(this.book, this.month);
  late final current = ym(book.now) == ym(month);
  late final prefix = ym(month);
  late final end = day(month, 31);
  late final income = book.total(prefix, true);
  late final expense = book.total(prefix, false);
  int get result => income - expense;
  late final cash = book.available();
  late final active = book.accounts
      .where((a) => a['type'] != 'Reserva')
      .map((a) => a['id'])
      .toSet();
  late final locked = {
    ...book.goals.map((g) => g['id']),
    ...book.of('Reserva').map((r) => r['id']),
  };
  late final history = book.period(prefix)
    ..sort((a, b) => b['paid'].compareTo(a['paid']));
  late final open = book.entries.reversed
      .where((r) => r['paid'] == null && r['date'].compareTo(end) <= 0)
      .toList();
  late final due = open
      .where(
        (r) =>
            active.contains(r['from']) &&
            (r['type'] == 'Despesa' ||
                r['type'] == 'Fatura' ||
                r['type'] == 'Arquivo' && r['credit'] != true),
      )
      .toList();
  late final bills = sum(due.where((r) => r['type'] == 'Fatura'));
  late final commitments = sum(due);
  late final int savingGoal = book.profile['savingGoal'] ?? 0;
  late final saved = history
      .where((r) => r['type'] == 'Transferência')
      .fold<int>(0, (n, r) {
        if (active.contains(r['from']) && locked.contains(r['to'])) {
          return n + (r['v'] as int);
        }
        if (locked.contains(r['from']) && active.contains(r['to'])) {
          return n - (r['v'] as int);
        }
        return n;
      });
  int get remainingGoal => max(0, savingGoal - max(0, saved));
  int get free => cash - commitments - remainingGoal;
  int get days =>
      DateTime(book.now.year, book.now.month + 1, 0).day - book.now.day + 1;
  int get daily => max(0, free) ~/ days;
  late final expenses = history
      .where((r) => ['Despesa', 'Compra'].contains(r['type']))
      .toList();
  late final byCategory = group(expenses, 'cat');
  late final byMethod = group(expenses, 'method');
  static List<MapEntry<String, int>> group(
    Iterable<RecordData> rows,
    String field,
  ) {
    final totals = <String, int>{};
    for (final r in rows) {
      final String key = field == 'method' && r['type'] == 'Compra'
          ? 'Crédito'
          : r[field] ?? (field == 'cat' ? 'Outros' : 'Não informado');
      totals[key] = (totals[key] ?? 0) + (r['v'] as int);
    }
    return totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  late final nextBills = sum(
    book.entries.where(
      (r) =>
          r['type'] == 'Fatura' &&
          r['paid'] == null &&
          r['date'].startsWith(ym(shift(month, 1))),
    ),
  );
  late final previous = shift(month, -1);
  late final priorExpenses = book
      .period(ym(previous))
      .where(
        (r) =>
            ['Despesa', 'Compra'].contains(r['type']) &&
            (!current || r['paid'].compareTo(day(previous, book.now.day)) <= 0),
      );
  List<String> insights(String Function(int) fmt) {
    final list = <String>[];
    final prior = sum(priorExpenses);
    if (prior > 0 && prior != expense) {
      final change = (((expense - prior).abs() * 100) / prior).toStringAsFixed(
        0,
      );
      list.add(
        'Você gastou $change% a ${expense > prior ? "mais" : "menos"} que no mês anterior${current ? " até o dia ${int.parse(day(previous, book.now.day).substring(8))}" : ""}.',
      );
    }
    final old = Map.fromEntries(group(priorExpenses, 'cat'));
    final increases =
        byCategory
            .where((e) => (old[e.key] ?? 0) > 0 && e.value > old[e.key]!)
            .toList()
          ..sort(
            (a, b) => (b.value - old[b.key]!).compareTo(a.value - old[a.key]!),
          );
    if (increases.isNotEmpty) {
      final e = increases.first;
      list.add(
        '${e.key} teve o maior aumento entre as categorias presentes nos dois períodos, com ${fmt(e.value - old[e.key]!)} a mais.',
      );
    }
    final fixed = book
        .of('Mensal')
        .where(
          (r) =>
              r['active'] == true &&
              r['income'] == false &&
              r['date'].compareTo(end) <= 0,
        );
    if (fixed.isNotEmpty) {
      list.add('Seus gastos fixos ativos somam ${fmt(sum(fixed))} por mês.');
    }
    return list;
  }
}
