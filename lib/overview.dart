part of 'home.dart';

const palette = [
  Color(0xff17a886),
  Color(0xff7878eb),
  Color(0xffee9651),
  Color(0xff4aa5d8),
  Color(0xffd66286),
  Color(0xffb09a43),
  Color(0xff5cab77),
  Color(0xff9279a8),
];
IconData categoryIcon(String? category) => switch (category) {
  'Alimentação' => Icons.restaurant_rounded,
  'Casa' => Icons.home_outlined,
  'Saúde' => Icons.favorite_outline,
  'Transporte' => Icons.directions_car_outlined,
  'Salário' => Icons.payments_outlined,
  'Lazer' => Icons.sports_esports_outlined,
  'Crédito' => Icons.credit_card,
  'Pix' => Icons.pix,
  'Dinheiro' => Icons.local_atm,
  'Débito' => Icons.credit_card_outlined,
  _ => Icons.sell_outlined,
};

class _Waves extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.clipRect(Offset.zero & size);
    final pen = Paint()
      ..color = const Color(0x3260ecc3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    for (int i = 0; i < 19; i++) {
      final dx = i * w * .014;
      final path = Path()
        ..moveTo(w * .38 + dx, h + 25)
        ..cubicTo(
          w * .80 + dx,
          h * .63,
          w * .43 + dx,
          -h * .15,
          w * 1.16 + dx,
          -h * .14 + i * 4,
        );
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_Waves old) => false;
}

class _Ring extends CustomPainter {
  final List<MapEntry<String, int>> groups;
  final int total;
  final double progress;
  _Ring(this.groups, this.total, this.progress);
  @override
  void paint(Canvas canvas, Size s) {
    final bounds = (Offset.zero & s).deflate(12);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20;
    double at = -pi / 2;
    for (final (i, e) in groups.indexed) {
      final arc = e.value / total * 2 * pi * progress;
      final gap = groups.length == 1 ? 0.0 : min(.04, arc * .18);
      canvas.drawArc(
        bounds,
        at + gap / 2,
        arc - gap,
        false,
        pen..color = palette[i % palette.length],
      );
      at += arc;
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      groups != old.groups || progress != old.progress;
}

extension _Overview on _Home {
  Widget hint(String label) => Text(
    label,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      height: 1.4,
    ),
  );
  Widget helper(IconData icon, String title, String body, {Widget? button}) =>
      panel(title, [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: hint(body)),
          ],
        ),
        if (button != null)
          Align(alignment: Alignment.centerLeft, child: button),
      ]);

  Widget cashCard(Monthly m) {
    final negative = m.free < 0;
    final label = m.current
        ? (negative ? 'Faltam para fechar o mês' : 'Livre para gastar no mês')
        : month.isBefore(book.now)
        ? 'Saldo no fim do mês'
        : 'Saldo previsto no fim do mês';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xff103936), Color(0xff006653), Color(0xff018368)],
          end: Alignment.bottomRight,
        ),
      ),
      child: CustomPaint(
        painter: _Waves(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 20, 20),
          child: DefaultTextStyle.merge(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              height: 1.2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (m.current)
                      IconButton(
                        tooltip: 'Entender o cálculo',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => details(m),
                        icon: const Icon(
                          Icons.info_outline_rounded,
                          size: 21,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  child: Text(
                    fmt(
                      m.current
                          ? m.free.abs()
                          : month.isBefore(book.now)
                          ? book.available(end)
                          : projected,
                    ),
                    style: TextStyle(
                      fontSize: 39,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.4,
                      color: negative && m.current
                          ? const Color(0xffffd6ae)
                          : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (m.current)
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0x30122826),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    child: Text(
                      negative
                          ? 'Confira suas pendências e a meta de economia.'
                          : '${fmt(m.daily)} por dia  ·  ${m.days == 1 ? "só hoje" : "${m.days} dias restantes"}',
                      style: const TextStyle(
                        color: Color(0xffbeffe4),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const Divider(color: Colors.white24, height: 30),
                if (m.current) ...[
                  line('Saldo de hoje', m.cash),
                  const SizedBox(height: 10),
                  line('Contas e faturas', -m.commitments),
                  if (m.nextBills > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Faturas do próximo mês à parte · ${fmt(m.nextBills)}',
                      style: const TextStyle(
                        color: Color(0xffc3f6df),
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (m.remainingGoal > 0) ...[
                    const SizedBox(height: 10),
                    line('Falta guardar', -m.remainingGoal),
                  ],
                ] else ...[
                  line(
                    'Entradas pendentes',
                    sum(m.open.where((r) => r['type'] == 'Receita')),
                  ),
                  line('Compromissos em aberto', m.commitments),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void details(Monthly m) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Como calculamos'),
      content: SizedBox(
        width: 390,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              line('Bancos e carteiras', m.cash),
              line('Contas em aberto', m.bills - m.commitments),
              line('Faturas em aberto', -m.bills),
              line('Falta guardar', -m.remainingGoal),
              const Divider(),
              line('Livre no mês', m.free),
              hint(
                'Descontamos os vencimentos registrados até ${br(m.end)}, inclusive atrasados. Salários pendentes, reservas e caixinhas ficam fora do saldo de hoje. Dividimos o que sobra pelos dias restantes, incluindo hoje.',
              ),
              if (m.nextBills > 0)
                hint(
                  'Faturas do próximo mês de ${fmt(m.nextBills)} ainda não foram descontadas.',
                ),
              line(
                'Saldo previsto com pendências',
                book.available(m.end, true),
              ),
              hint(
                'O previsto inclui entradas ainda não recebidas. A meta de economia só movimenta saldo quando você faz um depósito.',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );

  Widget shortcuts() => LayoutBuilder(
    builder: (_, bounds) {
      Widget action(String label, IconData icon, bool primary) => Expanded(
        child: FilledButton.icon(
          onPressed: () => edit(label),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            backgroundColor: primary
                ? const Color(0xff00745c)
                : Theme.of(context).colorScheme.primaryContainer,
            foregroundColor: primary
                ? Colors.white
                : Theme.of(context).colorScheme.onPrimaryContainer,
          ),
          icon: Icon(icon, size: 19),
          label: FittedBox(child: Text(label)),
        ),
      );
      return Row(
        spacing: 8,
        children: [
          action('Despesa', Icons.remove_rounded, true),
          action('Receita', Icons.add_rounded, false),
          if (book.accounts.length > 1)
            if (bounds.maxWidth < 410)
              IconButton.filledTonal(
                tooltip: 'Transferência',
                onPressed: () => edit('Transferência'),
                icon: const Icon(Icons.swap_horiz_rounded),
              )
            else
              action('Transferência', Icons.swap_horiz_rounded, false),
        ],
      );
    },
  );

  Widget summary(Monthly m) {
    Widget stat(String name, int value, IconData icon, Color color) => Row(
      children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: color.withValues(alpha: .13),
          child: Icon(icon, color: color, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(name)),
        Expanded(
          child: FittedBox(
            alignment: Alignment.centerRight,
            fit: BoxFit.scaleDown,
            child: Text(
              fmt(value),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
    return panel('Resumo do mês', [
      stat('Receitas', m.income, Icons.south_west_rounded, green),
      stat('Gastos', m.expense, Icons.north_east_rounded, coral),
      const Divider(height: 8),
      stat(
        'Resultado',
        m.result,
        Icons.balance_rounded,
        const Color(0xff8380eb),
      ),
      if (m.income > 0 && !hidden)
        hint(
          m.result >= 0
              ? 'Sobraram ${(100 * m.result / m.income).toStringAsFixed(1).replaceAll('.', ',')}% da renda recebida.'
              : 'Você gastou mais do que recebeu neste mês.',
        ),
      if (m.current) line('Saldo previsto', projected),
      if (m.expenses.any((e) => e['type'] == 'Compra'))
        hint(
          'Compras no crédito entram no gasto pelo valor total na data da compra.',
        ),
    ]);
  }

  void showCosts(Monthly m, String key, bool methods) {
    final items = m.expenses
        .where(
          (r) =>
              (methods
                  ? (r['type'] == 'Compra'
                        ? 'Crédito'
                        : r['method'] ?? 'Não informado')
                  : r['cat'] ?? 'Outros') ==
              key,
        )
        .toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              line(key, sum(items)),
              const Divider(),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (_, i) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(items[i]['name']),
                    subtitle: Text(
                      '${br(items[i]['paid'])} · ${book.label(items[i]['from'])}',
                    ),
                    trailing: Text(fmt(items[i]['v'])),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget breakdown(Monthly m) {
    if (m.expense <= 0) {
      return helper(
        Icons.pie_chart_outline_rounded,
        'Para onde foi o dinheiro?',
        'Registre um gasto para ver quanto foi para cada categoria e forma de pagamento.',
      );
    }
    final groups = byMethod ? m.byMethod : m.byCategory;
    final ring = GestureDetector(
      onTapUp: (d) {
        final p = d.localPosition - const Offset(74, 74);
        if (p.distance < 48 || p.distance > 74) {
          return;
        }
        final v =
            ((atan2(p.dy, p.dx) + pi / 2) % (2 * pi)) * m.expense / (2 * pi);
        var n = 0;
        for (final e in groups) {
          n += e.value;
          if (v < n) {
            showCosts(m, e.key, byMethod);
            break;
          }
        }
      },
      child: SizedBox.square(
        dimension: 148,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 550),
          builder: (_, value, child) => CustomPaint(
            painter: _Ring(groups, m.expense, value),
            child: child,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Gastos'),
                SizedBox(
                  width: 92,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      fmt(m.expense),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final legend = Column(
      children: [
        for (final (i, item) in groups.indexed)
          InkWell(
            onTap: () => showCosts(m, item.key, byMethod),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(
                    categoryIcon(item.key),
                    size: 19,
                    color: palette[i % palette.length],
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item.key)),
                  const SizedBox(width: 5),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        fmt(item.value),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (!hidden)
                        Text(
                          '${(100 * item.value / m.expense).toStringAsFixed(0)}%',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                  const Icon(Icons.chevron_right, size: 16),
                ],
              ),
            ),
          ),
      ],
    );
    return panel('Para onde foi o dinheiro?', [
      Wrap(
        spacing: 8,
        children: [
          for (final method in [false, true])
            ChoiceChip(
              showCheckmark: false,
              selected: byMethod == method,
              onSelected: (_) => switchBreakdown(method),
              label: Text(method ? 'Pagamento' : 'Categoria'),
            ),
        ],
      ),
      LayoutBuilder(
        builder: (_, box) => hidden
            ? legend
            : box.maxWidth < 360
            ? Column(children: [ring, legend])
            : Row(
                children: [
                  ring,
                  const SizedBox(width: 18),
                  Expanded(child: legend),
                ],
              ),
      ),
    ]);
  }

  Widget salaryPanel(Monthly m) {
    final payday = salary;
    final occurrence = payday == null
        ? null
        : book.entries.reversed
              .where((r) => r['key'] == '${payday['id']}-$keyMonth')
              .firstOrNull;
    return panel('Salário e economia', [
      if (payday == null)
        hint(
          'Cadastre o próximo salário líquido. A previsão se repete todo mês e você confirma quando receber.',
        )
      else ...[
        line('Salário · dia ${payday['day']}', payday['v']),
        if (payday['active'] != true)
          hint('Recorrência pausada')
        else if (occurrence != null)
          if (occurrence['paid'] == null)
            OutlinedButton.icon(
              onPressed: () =>
                  edit('Receita', old: occurrence, confirmIncome: true),
              icon: const Icon(Icons.payments_outlined),
              label: Text('Confirmar recebimento · ${br(occurrence['date'])}'),
            )
          else
            hint('Recebido em ${br(occurrence['paid'])}')
        else if (payday['date'].compareTo(book.today) > 0)
          hint('Primeiro pagamento em ${br(payday['date'])}'),
      ],
      if (m.savingGoal > 0) ...[
        line('Guardar todo mês', m.savingGoal),
        line('Depósitos líquidos no mês', m.saved),
      ],
      actions([
        TextButton.icon(
          onPressed: () => configure(),
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(payday == null ? 'Configurar salário' : 'Editar salário'),
        ),
        TextButton(
          onPressed: () => configure(onlyGoal: true),
          child: const Text('Quanto guardar'),
        ),
      ]),
    ]);
  }

  List<Widget> dashboard() {
    final m = Monthly(book, month);
    final alerts = hidden ? <String>[] : m.insights(fmt);
    final open = m.current
        ? pending.where((r) => r['type'] != 'Receita').toList()
        : pending.where((r) => r['date'].startsWith(keyMonth)).toList();
    final overdue = open
        .where((r) => r['date'].compareTo(book.today) < 0)
        .length;
    final empty =
        m.current &&
        book.entries.isEmpty &&
        book.available() == 0 &&
        book.accounts.length == 1;
    final hero = cashCard(m), stats = summary(m);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [hero, shortcuts()],
    );
    final upcoming = panel('Próximos vencimentos', [
      if (overdue == 0 &&
          open.isNotEmpty &&
          open.first['date'].compareTo(
                iso(book.now.add(const Duration(days: 7))),
              ) <=
              0)
        hint('Há pagamentos nos próximos 7 dias.'),
      if (overdue > 0)
        Text(
          '$overdue em atraso',
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontWeight: FontWeight.bold,
          ),
        ),
      if (open.isEmpty)
        hint(
          'Nenhuma conta em aberto. Adicione um gasto fixo para acompanhar os próximos vencimentos.',
        ),
      for (final r in open.take(3)) movement(r),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => go(3),
          icon: const Icon(Icons.calendar_today_outlined, size: 17),
          label: const Text('Ver planejamento'),
        ),
      ),
    ]);
    final wallet = panel('Seu patrimônio', [
      line('Caixinhas', book.boxes()),
      line('Reservas', book.reserved() - book.boxes()),
      line('Patrimônio líquido', book.worth(book.today)),
      if (book.goals.isNotEmpty)
        TextButton(
          onPressed: () => go(5),
          child: const Text('Acompanhar metas'),
        ),
    ]);
    final latest = panel('Últimas movimentações', [
      ...m.history.take(5).map(movement),
      TextButton(onPressed: () => go(1), child: const Text('Ver extrato')),
    ]);
    final setup = helper(
      Icons.account_balance_wallet_outlined,
      'Comece pelo saldo de hoje',
      'Informe o dinheiro que já tem. Se o salário deste mês já está no saldo, configure a partir do próximo pagamento.',
      button: FilledButton.tonal(
        onPressed: () =>
            edit('Banco', old: book.rows.firstWhere((r) => r['id'] == 'base')),
        child: const Text('Informar saldo inicial'),
      ),
    );
    final tips = panel('Neste mês', [
      for (final s in alerts)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.insights_rounded, size: 20, color: green),
            const SizedBox(width: 10),
            Expanded(child: Text(s)),
          ],
        ),
    ]);
    final left = [
      main,
      if (empty) setup,
      breakdown(m),
      if (m.history.isNotEmpty) latest,
    ];
    final right = [
      stats,
      if (m.current && (empty || salary == null)) salaryPanel(m),
      upcoming,
      if (alerts.isNotEmpty) tips,
      if (m.current && !empty && salary != null) salaryPanel(m),
      if (m.current) wallet,
    ];
    if (MediaQuery.sizeOf(context).width >= 1080) {
      Widget stack(List<Widget> list) => Column(
        spacing: 16,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: list,
      );
      return [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            Expanded(flex: 55, child: stack(left)),
            Expanded(flex: 45, child: stack(right)),
          ],
        ),
      ];
    }
    return [
      main,
      if (empty) setup,
      if (empty && m.current) salaryPanel(m),
      stats,
      if (overdue > 0) upcoming,
      breakdown(m),
      if (alerts.isNotEmpty) tips,
      if (overdue == 0) upcoming,
      if (m.history.isNotEmpty) latest,
      if (m.current && !empty) salaryPanel(m),
      if (m.current) wallet,
    ];
  }
}
