import 'dart:math';

typedef RecordData = Map<String, dynamic>;
String iso(DateTime d) => d.toIso8601String().substring(0, 10);
String ym(DateTime d) => iso(d).substring(0, 7);
DateTime shift(DateTime d, int n) => DateTime(d.year, d.month + n);
String day(DateTime m, int n) => iso(
  DateTime(
    m.year,
    m.month,
    min(n, shift(m, 1).subtract(const Duration(hours: 12)).day),
  ),
);
String br(String d) => d.split('-').reversed.join('/');
String money(int n) =>
    '${n < 0 ? '-' : ''}R\$ ${(n.abs() ~/ 100).toString().replaceAllMapped(RegExp(r'\d(?=(\d{3})+$)'), (m) => '${m[0]}.')},${(n.abs() % 100).toString().padLeft(2, '0')}';
int cents(String s) {
  s = s.trim();
  if (RegExp(r'^-?\d+\.\d{1,2}$').hasMatch(s)) {
    s = s.replaceAll('.', ',');
  }
  if (!RegExp(r'^-?(?:\d+|\d{1,3}(?:\.\d{3})+)(,\d{1,2})?$').hasMatch(s)) {
    throw 'Use o formato 1.234,56';
  }
  final p = s.replaceAll('.', '').split(',');
  final n = int.tryParse(
    p.first + (p.length == 1 ? '00' : p.last.padRight(2, '0')),
  );
  if (n == null || n.abs() > 999999999999) {
    throw 'Valor fora da faixa';
  }
  return n;
}

int legacy(num? n) => ((n ?? 0) * 100).round();
int sum(Iterable<RecordData> rows) =>
    rows.fold(0, (a, r) => a + (r['v'] as int));
List<RecordData> migrate(RecordData u, DateTime now) {
  final today = iso(now);
  final rows = <RecordData>[
    {
      'id': 'profile',
      'type': 'profile',
      'categories':
          u['categories'] ??
          [
            'Alimentação',
            'Casa',
            'Transporte',
            'Saúde',
            'Lazer',
            'Salário',
            'Outros',
          ],
      'notes': u['notesByMonth'] ?? {},
    },
    {
      'id': 'base',
      'type': 'Banco',
      'name': 'Conta principal',
      'v': legacy(u['initialBalance']),
      'date': '0001-01-01',
    },
  ];
  for (final t in u['transactions'] ?? []) {
    final date = iso(DateTime.parse(t['date']));
    final income = t['isIncome'] ?? t['ganho'] ?? false;
    rows.add({
      'id': 't${t['id']}',
      'type': t['tag'] == 'meta'
          ? 'Arquivo'
          : income
          ? 'Receita'
          : 'Despesa',
      'name': t['description'],
      'cat': t['category'],
      'tag': t['tag'] ?? '',
      'v': legacy(t['amount']),
      'date': date,
      'paid': date.compareTo(today) <= 0 ? date : null,
      'from': 'base',
      'credit': income,
      if (t['recurringId'] != null)
        'key': 'r${t['recurringId']}-${date.substring(0, 7)}',
    });
  }
  for (final g in u['goals'] ?? []) {
    rows.add({
      'id': 'g${g['id']}',
      'type': 'Meta',
      'name': g['name'],
      'date': iso(DateTime.parse(g['deadline'])),
      'v': legacy(g['target'] ?? g['objetivo']),
      'opening': legacy(g['saved'] ?? g['guardado']),
    });
  }
  for (final r in u['recurringEntries'] ?? []) {
    rows.add({
      'id': 'r${r['id']}',
      'type': 'Mensal',
      'name': r['name'],
      'cat': r['category'],
      'v': legacy(r['amount']),
      'date': day(now, r['dayOfMonth']),
      'day': r['dayOfMonth'],
      'income': r['isIncome'],
      'active': r['active'],
      'from': 'base',
    });
  }
  if (rows.map((r) => r['id']).toSet().length != rows.length) {
    throw 'Há identificadores repetidos. Revise o cadastro original.';
  }
  return rows;
}

const banks = ['Banco', 'Carteira', 'Reserva'];
const moves = [
  'Receita',
  'Despesa',
  'Transferência',
  'Arquivo',
  'Compra',
  'Fatura',
];
String status(RecordData r, String today) => r['paid'] != null
    ? 'Pago'
    : r['date'].compareTo(today) < 0
    ? 'Atrasado'
    : 'Pendente';
List<RecordData> purchase(
  RecordData card,
  String id,
  String name,
  String cat,
  int total,
  DateTime date,
  int count,
) {
  final close = card['close'] as int, due = card['due'] as int;
  if (count < 1 || total < count) {
    throw 'Cada parcela deve ter ao menos um centavo.';
  }
  final first = shift(
    date,
    (iso(date).compareTo(day(date, close)) >= 0 ? 1 : 0) +
        (due <= close ? 1 : 0),
  );
  return [
    for (int i = 0; i < count; i++)
      {
        'id': '${id}_$i',
        'name': '$name · ${i + 1}/$count',
        'type': 'Compra',
        'method': 'Crédito',
        'created': DateTime.now().millisecondsSinceEpoch,
        'cat': cat,
        'from': card['id'],
        'v': total ~/ count + (i < total % count ? 1 : 0),
        'date': iso(date),
        'paid': iso(date),
        'bill': day(shift(first, i), due),
      },
  ];
}

class Ledger {
  final List<RecordData> rows;
  final DateTime now;
  late final today = iso(now);
  late final accounts = rows.where((r) => banks.contains(r['type'])).toList();
  late final goals = of('Meta');
  late final cards = of('Cartão');
  late final entries = rows.where((r) => moves.contains(r['type'])).toList();
  List<RecordData> of(String type) =>
      rows.where((r) => r['type'] == type).toList();
  RecordData get profile => of('profile').single;
  String label(String? id) =>
      rows.where((r) => r['id'] == id).firstOrNull?['name'] ?? '';
  Ledger(this.rows, this.now, DateTime month) {
    // A chave continua no registro de exclusão para impedir a recriação.
    final keys = rows.map((r) => r['key']).toSet();
    for (final r in of('Mensal').where((r) => r['active'] == true)) {
      for (
        var m = shift(DateTime.parse(r['date']), 0);
        !m.isAfter(shift(month.isAfter(now) ? month : now, 1));
        m = shift(m, 1)
      ) {
        final key = '${r['id']}-${ym(m)}';
        if (keys.add(key)) {
          entries.add({
            'type': r['income'] ? 'Receita' : 'Despesa',
            'id': key,
            'key': key,
            'date': day(m, r['day']),
            'name': r['name'],
            'from': r['from'],
            'v': r['v'],
            'cat': r['cat'],
          });
        }
      }
    }
    for (final c in cards) {
      final items = of('Compra').where((r) => r['from'] == c['id']);
      for (final b in items.map((r) => r['bill']).toSet()) {
        final key = 'bill-${c['id']}-$b';
        final remaining =
            sum(items.where((r) => r['bill'] == b)) -
            sum(
              of('Fatura').where((r) => r['to'] == c['id'] && r['bill'] == b),
            );
        if (remaining > 0) {
          entries.add({
            'id': key,
            'type': 'Fatura',
            'from': 'base',
            'to': c['id'],
            'bill': b,
            'date': b,
            'v': remaining,
            'name': 'Fatura · ${c['name']}',
          });
        }
      }
    }
    entries.sort((a, b) {
      final int byDate = b['date'].compareTo(a['date']);
      return byDate != 0
          ? byDate
          : (b['created'] as int? ?? 0).compareTo(a['created'] ?? 0);
    });
  }
  int balance(RecordData a, [String? end, bool forecast = false]) {
    final cutoff = end ?? today;
    int n = a['type'] == 'Meta'
        ? a['opening'] ?? 0
        : a['date'].compareTo(cutoff) <= 0
        ? a['v']
        : 0;
    for (final r in entries) {
      final d = r['paid'] ?? (forecast ? r['date'] : null);
      if (d == null || d.compareTo(cutoff) > 0) {
        continue;
      }
      final v = r['v'] as int;
      if (r['from'] == a['id']) {
        n += r['type'] == 'Receita' || r['type'] == 'Arquivo' && r['credit']
            ? v
            : -v;
      }
      if (r['to'] == a['id']) {
        n += v;
      }
    }
    return n;
  }

  int available([String? end, bool forecast = false]) => accounts
      .where((a) => a['type'] != 'Reserva')
      .fold<int>(0, (n, a) => n + balance(a, end, forecast));
  int boxes() => goals.fold<int>(0, (n, g) => n + balance(g));
  int reserved() => [
    ...goals,
    ...accounts.where((r) => r['type'] == 'Reserva'),
  ].fold<int>(0, (n, a) => n + balance(a));
  int worth(String end) {
    int n = accounts.fold<int>(0, (n, a) => n + balance(a, end));
    for (final a in goals) {
      n += balance(a, end);
    }
    for (final r in entries) {
      if (r['type'] == 'Arquivo' && r['date'].compareTo(end) > 0) {
        n += r['credit'] ? r['v'] as int : -(r['v'] as int);
      }
      if (r['paid'] != null && r['paid'].compareTo(end) <= 0) {
        if (r['type'] == 'Compra') {
          n -= r['v'] as int;
        }
        if (r['type'] == 'Fatura') {
          n += r['v'] as int;
        }
      }
    }
    return n;
  }

  List<RecordData> period(String prefix) => entries
      .where((r) => r['paid'] != null && r['paid'].startsWith(prefix))
      .toList();
  int total(String prefix, bool income) => sum(
    period(prefix).where(
      (r) => income
          ? r['type'] == 'Receita'
          : ['Compra', 'Despesa'].contains(r['type']),
    ),
  );
}

String csv(Iterable<RecordData> entries, [String Function(String?)? label]) {
  String cell(dynamic v) {
    var s = (v ?? '').toString();
    if (RegExp(r'^\s*[=+@-]').hasMatch(s)) {
      s = "'$s";
    }
    return '"${s.replaceAll('"', '""')}"';
  }

  return [
    'Data;Tipo;Descrição;Categoria;Valor (BRL);Pagamento;Origem;Destino;Vencimento da fatura;Forma de pagamento',
    for (final r in entries)
      [
        r['date'],
        r['type'],
        r['name'],
        r['cat'],
        money(r['v']).substring(3).trim(),
        r['paid'],
        label?.call(r['from']) ?? r['from'],
        label?.call(r['to']) ?? r['to'],
        r['bill'],
        r['type'] == 'Compra' ? 'Crédito' : r['method'],
      ].map(cell).join(';'),
  ].join('\r\n');
}
