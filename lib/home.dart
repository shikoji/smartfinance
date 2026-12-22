import 'dart:async';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'store.dart';
import 'ledger.dart';
import 'clipboard.dart' if (dart.library.js_interop) 'download.dart';
part 'editor.dart';
part 'reports.dart';

const sections = [
  'Início',
  'Extrato',
  'Contas',
  'Planejamento',
  'Cartões',
  'Caixinhas',
  'Relatórios',
];
const icons = [
  Icons.space_dashboard_outlined,
  Icons.swap_vert_rounded,
  Icons.account_balance_outlined,
  Icons.calendar_month_outlined,
  Icons.credit_card,
  Icons.savings_outlined,
  Icons.bar_chart_rounded,
];
const green = Color(0xff15977d), coral = Color(0xffdf715a);

class Home extends StatefulWidget {
  final Store store;
  final VoidCallback toggle;
  const Home({super.key, required this.store, required this.toggle});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  late var snapshots = widget.store.watch();
  late Ledger book;
  late int revision;
  int page = 0;
  bool hidden = false, busy = false;
  String filter = '', category = '', low = '', high = '', state = '';
  bool all = false;
  DateTimeRange? range;
  String? focusDay;
  Future<void> pickRange() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      initialDateRange: range,
    );
    if (selected != null && mounted) {
      setState(() {
        range = selected;
        all = false;
      });
    }
  }

  DateTime month = shift(DateTime.now(), 0);
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  String fmt(int v) => hidden ? '••••' : money(v);
  String get keyMonth => ym(month);
  String get end => day(month, 31);
  int get projected => book.available(end, true);
  void message(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> save(List<RecordData> changes, int rev) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.store.save(rev, changes);
    } catch (e) {
      message(
        e is String
            ? e
            : 'Não foi possível salvar. Confira a conexão e as permissões.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> remove(RecordData r) async {
    final rev = revision;
    if (await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Excluir ${r['name']}?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ==
        true) {
      await save([
        {'id': r['id'], 'type': 'removed', 'key': r['key']},
      ], rev);
    }
  }

  void selectMonth(DateTime date) => setState(() => month = date);
  void go(int n) => setState(() => page = n);
  Widget actions(List<Widget> items) =>
      Wrap(spacing: 8, runSpacing: 6, children: items);
  Widget add(String type, [String? title]) => FilledButton.tonalIcon(
    onPressed: () => edit(type),
    icon: const Icon(Icons.add, size: 18),
    label: Text(title ?? type),
  );
  Widget panel(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (children.isEmpty) const Text('Nenhum registro neste período.'),
          ...children,
        ],
      ),
    ),
  );
  Widget grid(List<Widget> children, [int columns = 2]) => LayoutBuilder(
    builder: (_, box) {
      final n = min(
        columns,
        max(1, (box.maxWidth + 12) ~/ (columns == 2 ? 360 : 165)),
      );
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final c in children)
            SizedBox(width: (box.maxWidth - 12 * (n - 1)) / n, child: c),
        ],
      );
    },
  );
  Widget line(String name, int v) => Row(
    children: [
      Expanded(child: Text(name)),
      Text(fmt(v), style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  );
  Widget movement(RecordData r) {
    final type = r['type'],
        income = type == 'Receita',
        editable = income || type == 'Despesa',
        pending = r['paid'] == null;
    final color = income
        ? green
        : ['Despesa', 'Compra'].contains(type)
        ? coral
        : Theme.of(context).colorScheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: editable
          ? () => edit(type, old: r)
          : type == 'Fatura' && pending
          ? () => edit(type, old: r)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: color.withValues(alpha: .12),
              child: Icon(
                income
                    ? Icons.south_west
                    : type == 'Compra' || type == 'Fatura'
                    ? Icons.credit_card
                    : type == 'Despesa'
                    ? Icons.north_east
                    : Icons.swap_horiz,
                color: color,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r['name'],
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    [
                      br(r['date']),
                      r['cat'] ?? (type == 'Arquivo' ? 'Caixinha' : type),
                      if (type != 'Transferência') book.label(r['from']),
                      status(r, book.today),
                    ].where((e) => e != '').join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Flexible(
              flex: 1,
              fit: FlexFit.loose,
              child: Text(
                fmt(r['v']),
                style: TextStyle(fontWeight: FontWeight.bold, color: color),
              ),
            ),
            if (editable)
              PopupMenuButton<String>(
                onSelected: (s) =>
                    s == 'Editar' ? edit(type, old: r) : remove(r),
                itemBuilder: (_) => [
                  for (final s in ['Editar', 'Excluir'])
                    PopupMenuItem(value: s, child: Text(s)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  List<RecordData> get pending =>
      book.entries.where((r) => r['paid'] == null).toList().reversed.toList();
  List<Widget> dashboard() {
    final inc = book.total(keyMonth, true),
        out = book.total(keyMonth, false),
        prev = book.total(ym(shift(month, -1)), false);
    final soon = pending
        .where(
          (r) =>
              r['type'] != 'Receita' &&
              r['date'].compareTo(iso(book.now.add(const Duration(days: 7)))) <=
                  0,
        )
        .length;
    final risk = pending
        .where((r) => r['date'].compareTo(end) <= 0)
        .map(
          (r) => r['date'].compareTo(book.today) < 0
              ? book.today
              : r['date'] as String,
        )
        .toSet()
        .where((d) => book.available(d, true) < 0)
        .firstOrNull;
    return [
      grid([
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xff102d39), Color(0xff00685d)],
              end: Alignment.bottomRight,
            ),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                const Text('Saldo disponível hoje'),
                FittedBox(
                  child: Text(
                    fmt(book.available()),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                line('Caixinhas', book.boxes()),
                if (book.accounts.any((a) => a['type'] == 'Reserva'))
                  line('Contas de reserva', book.reserved() - book.boxes()),
                line('Patrimônio líquido', book.worth(book.today)),
              ],
            ),
          ),
        ),
        panel('Fluxo de ${br(keyMonth)}', [
          line('Receitas', inc),
          line('Despesas', out),
          const Divider(),
          line('Disponível previsto', projected),
        ]),
      ]),
      actions([add('Receita'), add('Despesa'), add('Transferência')]),
      if (soon > 0 || risk != null || projected < 0 || out > prev && prev > 0)
        panel('Pontos de atenção', [
          if (soon > 0)
            Text('$soon compromisso(s) em atraso ou nos próximos 7 dias.'),
          if (risk != null || projected < 0)
            Text('Risco de saldo negativo em ${br(risk ?? end)}.'),
          if (out > prev && prev > 0)
            Text('Despesas ${fmt(out - prev)} acima do mês anterior.'),
        ]),
      grid([
        chart(false),
        panel('Próximos vencimentos', pending.take(4).map(movement).toList()),
      ]),
      panel(
        'Últimas movimentações',
        (book.entries.where((r) => r['paid'] != null).toList()
              ..sort((a, b) => b['paid'].compareTo(a['paid'])))
            .take(5)
            .map(movement)
            .toList(),
      ),
    ];
  }

  List<Widget> statement() {
    final cats = book.entries.map((r) => r['cat']).whereType<String>().toSet()
      ..add(category);
    int? parse(String s) {
      try {
        return cents(s);
      } catch (_) {
        return null;
      }
    }

    final a = parse(low), b = parse(high);
    Widget input(String label, String initial, ValueChanged<String> set) =>
        SizedBox(
          width: 150,
          child: TextFormField(
            initialValue: initial,
            decoration: InputDecoration(labelText: label),
            onChanged: (s) => setState(() => set(s)),
          ),
        );
    Widget choice(
      String value,
      String label,
      Iterable<String> options,
      ValueChanged<String> set,
    ) => DropdownButton<String>(
      value: value,
      items: [
        for (final s in {'', ...options})
          DropdownMenuItem(value: s, child: Text(s.isEmpty ? label : s)),
      ],
      onChanged: (v) => setState(() => set(v!)),
    );
    final list = book.entries
        .where(
          (r) =>
              (range == null
                  ? all || r['date'].startsWith(keyMonth)
                  : r['date'].compareTo(iso(range!.start)) >= 0 &&
                        r['date'].compareTo(iso(range!.end)) <= 0) &&
              (category == '' || category == r['cat']) &&
              (state == '' || state == status(r, book.today)) &&
              r['name'].toLowerCase().contains(filter.toLowerCase()) &&
              r['v'] >= (a ?? 0) &&
              (b == null || r['v'] <= b),
        )
        .toList();
    return [
      actions([
        add('Receita'),
        add('Despesa'),
        add('Categoria'),
        add('Transferência'),
      ]),
      actions([
        OutlinedButton.icon(
          onPressed: pickRange,
          icon: const Icon(Icons.date_range),
          label: Text(
            range == null
                ? 'Período'
                : '${br(iso(range!.start))} – ${br(iso(range!.end))}',
          ),
        ),
        if (range != null)
          IconButton(
            onPressed: () => setState(() => range = null),
            icon: const Icon(Icons.clear),
          ),
        input('Buscar', filter, (v) => filter = v),
        choice(category, 'Categorias', cats, (v) => category = v),
        choice(state, 'Situação', [
          'Pago',
          'Pendente',
          'Atrasado',
        ], (v) => state = v),
        input('Mínimo (R\$)', low, (v) => low = v),
        input('Máximo (R\$)', high, (v) => high = v),
        FilterChip(
          label: const Text('Todos os meses'),
          selected: all,
          onSelected: (v) => setState(() {
            all = v;
            range = null;
          }),
        ),
      ]),
      if (low != '' && a == null || high != '' && b == null)
        const Text('Use valores como 120,50.'),
      Text(
        '${list.length} movimentações',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      for (final r in list)
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: movement(r),
          ),
        ),
    ];
  }

  List<Widget> accounts() => [
    actions([for (final t in banks) add(t), add('Transferência')]),
    grid([
      for (final a in book.accounts)
        panel(a['name'], [
          line(a['type'], book.balance(a)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => edit(a['type'], old: a),
              child: const Text('Editar conta e saldo inicial'),
            ),
          ),
        ]),
    ]),
  ];
  List<Widget> savings() => [
    actions([add('Meta')]),
    grid([for (final g in book.goals) goalPanel(g)]),
  ];
  Widget goalPanel(RecordData g) {
    final saved = book.balance(g),
        target = g['v'] as int,
        d = DateTime.parse(g['date']);
    final months = max(
      1,
      (d.year - book.now.year) * 12 + d.month - book.now.month + 1,
    );
    final progress = target <= 0 ? 1.0 : saved / target;
    return panel(g['name'], [
      line('Até ${br(g['date'])}', target),
      line(
        hidden
            ? 'Guardado'
            : '${(progress * 100).toStringAsFixed(1)}% guardado',
        saved,
      ),
      LinearProgressIndicator(value: hidden ? 0 : progress.clamp(0, 1)),
      line(
        g['date'].compareTo(book.today) < 0
            ? 'Prazo encerrado · falta'
            : 'Necessário por mês',
        (max(0, target - saved) + months - 1) ~/ months,
      ),
      actions([
        TextButton(
          onPressed: () => edit('Transferência', dest: g['id']),
          child: const Text('Depositar'),
        ),
        TextButton(
          onPressed: () => edit('Transferência', source: g['id']),
          child: const Text('Retirar'),
        ),
        IconButton(
          onPressed: () => edit('Meta', old: g),
          icon: const Icon(Icons.edit_outlined),
        ),
      ]),
    ]);
  }

  List<Widget> credit() => [
    actions([add('Cartão')]),
    grid([
      for (final c in book.cards)
        panel(c['name'], [
          line('Limite disponível', book.balance(c)),
          Text('Fecha dia ${c['close']} · vence dia ${c['due']}'),
          FilledButton.tonal(
            onPressed: () => edit('Compra', source: c['id']),
            child: const Text('Adicionar compra'),
          ),
          for (final r in book.entries.reversed.where(
            (r) => r['type'] == 'Fatura' && r['to'] == c['id'],
          ))
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${br(r['date'])} · ${fmt(r['v'])}'),
              subtitle: Text(
                r['paid'] == null
                    ? status(r, book.today)
                    : 'Pago em ${br(r['paid'])}',
              ),
              children: [
                for (final p
                    in book
                        .of('Compra')
                        .where(
                          (p) => p['from'] == c['id'] && p['bill'] == r['bill'],
                        ))
                  line(p['name'], p['v']),
                if (r['paid'] == null)
                  TextButton(
                    onPressed: () => edit('Fatura', old: r),
                    child: const Text('Pagar fatura'),
                  ),
              ],
            ),
        ]),
    ]),
  ];
  List<Widget> plan() {
    final dates = pending
        .where((r) => r['date'].startsWith(keyMonth))
        .map((r) => r['date'])
        .toSet();
    final items = pending
        .where(
          (r) =>
              r['date'].startsWith(keyMonth) &&
              (!dates.contains(focusDay) || r['date'] == focusDay),
        )
        .toList();
    return [
      actions([
        add('Mensal', 'Fixa ou assinatura'),
        add('Receita'),
        add('Despesa'),
        add('Simular compra'),
        add('Anotação'),
      ]),
      panel('Projeção mensal', [
        line('Disponível no fim do mês', projected),
        Text(book.profile['notes'][keyMonth] ?? ''),
      ]),
      grid([
        panel('Calendário de vencimentos', [
          LayoutBuilder(
            builder: (_, box) {
              final width = box.maxWidth / 7;
              return Wrap(
                children: [
                  for (final title in ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
                    SizedBox(
                      width: width,
                      child: Center(child: Text(title)),
                    ),
                  for (int i = 0; i < month.weekday % 7; i++)
                    SizedBox(width: width, height: 36),
                  for (
                    int i = 1;
                    i <= DateTime(month.year, month.month + 1, 0).day;
                    i++
                  )
                    SizedBox(
                      width: width,
                      height: 36,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: focusDay == day(month, i)
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                        onPressed: dates.contains(day(month, i))
                            ? () => setState(
                                () => focusDay = focusDay == day(month, i)
                                    ? null
                                    : day(month, i),
                              )
                            : null,
                        child: Text(
                          '$i',
                          style: TextStyle(
                            fontWeight: dates.contains(day(month, i))
                                ? FontWeight.bold
                                : FontWeight.normal,
                            decoration: dates.contains(day(month, i))
                                ? TextDecoration.underline
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (items.isEmpty) const Text('Sem pendências neste mês.'),
          if (dates.contains(focusDay))
            TextButton(
              onPressed: () => setState(() => focusDay = null),
              child: const Text('Ver mês inteiro'),
            ),
          for (final d in items.map((e) => e['date']).toSet()) ...[
            Text(br(d), style: const TextStyle(fontWeight: FontWeight.bold)),
            ...items.where((r) => r['date'] == d).map(movement),
          ],
        ]),
        panel('Recorrências mensais', [
          for (final r in book.of('Mensal'))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r['name']),
              subtitle: Text('Dia ${r['day']} · ${fmt(r['v'])}'),
              value: r['active'],
              onChanged: (v) => save([
                {
                  ...r,
                  'active': v,
                  if (v && r['date'].compareTo(book.today) < 0)
                    'date': day(book.now, r['day']),
                },
                if (!v)
                  ...book.entries.where(
                    (e) =>
                        e['key'] != null &&
                        e['key'].startsWith("${r['id']}-") &&
                        e['date'].compareTo(book.today) < 0 &&
                        e['paid'] == null,
                  ),
              ], revision),
            ),
        ]),
      ]),
    ];
  }

  Widget signout() => IconButton(
    tooltip: 'Sair',
    onPressed: () => FirebaseAuth.instance.signOut(),
    icon: const Icon(Icons.logout),
  );
  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: snapshots,
    builder: (context, s) {
      if (s.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Não foi possível carregar os dados. Confira a rede e as regras do Firestore.',
                ),
                FilledButton(
                  onPressed: () =>
                      setState(() => snapshots = widget.store.watch()),
                  child: const Text('Tentar novamente'),
                ),
                signout(),
              ],
            ),
          ),
        );
      }
      if (!s.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      book = Ledger(s.data!.$1, DateTime.now(), month);
      revision = s.data!.$2;
      final wide = MediaQuery.sizeOf(context).width >= 900;
      final content = [
        dashboard,
        statement,
        accounts,
        plan,
        credit,
        savings,
        reports,
      ][page]();
      return Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(
            sections[page],
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'Ocultar ou mostrar valores',
              onPressed: () => setState(() => hidden = !hidden),
              icon: Icon(
                hidden
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
            IconButton(
              tooltip: 'Alternar tema',
              onPressed: widget.toggle,
              icon: const Icon(Icons.contrast),
            ),
            signout(),
          ],
        ),
        body: Row(
          children: [
            if (wide)
              NavigationRail(
                scrollable: true,
                extended: true,
                backgroundColor: Colors.transparent,
                leading: const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    '◢  SmartFinance',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 21),
                  ),
                ),
                selectedIndex: page,
                onDestinationSelected: go,
                destinations: [
                  for (int i = 0; i < 7; i++)
                    NavigationRailDestination(
                      icon: Icon(icons[i]),
                      label: Text(sections[i]),
                    ),
                ],
              ),
            Expanded(
              child: Column(
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if ([0, 1, 3, 6].contains(page))
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: () =>
                              setState(() => month = shift(month, -1)),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => month = shift(DateTime.now(), 0)),
                          child: Text(
                            MaterialLocalizations.of(
                              context,
                            ).formatMonthYear(month),
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              setState(() => month = shift(month, 1)),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: ListView.separated(
                        key: ValueKey(page),
                        padding: EdgeInsets.all(wide ? 24 : 12),
                        itemCount: content.length,
                        itemBuilder: (_, i) => content[i],
                        separatorBuilder: (_, i) => const SizedBox(height: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: min(page, 3),
                onDestinationSelected: (i) async {
                  if (i < 3) {
                    go(i);
                    return;
                  }
                  final n = await showModalBottomSheet<int>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (int j = 3; j < 7; j++)
                            ListTile(
                              leading: Icon(icons[j]),
                              title: Text(sections[j]),
                              onTap: () => Navigator.pop(ctx, j),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (n != null && mounted) {
                    go(n);
                  }
                },
                destinations: [
                  for (int i = 0; i < 3; i++)
                    NavigationDestination(
                      icon: Icon(icons[i]),
                      label: sections[i],
                    ),
                  const NavigationDestination(
                    icon: Icon(Icons.more_horiz),
                    label: 'Mais',
                  ),
                ],
              ),
      );
    },
  );
}
