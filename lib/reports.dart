part of 'home.dart';

extension _Reports on _Home {
  Widget chart(bool wealth) {
    final dates = [for (int i = -5; i <= 0; i++) shift(month, i)];
    final values = [
      for (final d in dates)
        if (wealth)
          book.worth(day(d, 31))
        else ...[
          book.total(ym(d), true),
          book.total(ym(d), false),
        ],
    ];
    final peak = values.map((n) => n.abs()).fold<int>(1, max);
    Widget bar(int n, Color color) => AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      width: 10,
      height: hidden ? 2 : max(2, 94 * n.abs() / peak),
      decoration: BoxDecoration(
        color: n < 0 ? coral : color,
        borderRadius: BorderRadius.circular(5),
      ),
    );
    return panel(wealth ? 'Patrimônio no fim do mês' : 'Receitas e despesas', [
      if (!wealth)
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '● Receitas    ',
                style: TextStyle(color: green),
              ),
              TextSpan(
                text: '● Despesas',
                style: TextStyle(color: coral),
              ),
            ],
          ),
        ),
      SizedBox(
        height: 128,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < 6; i++)
              Expanded(
                child: Tooltip(
                  message: wealth
                      ? fmt(values[i])
                      : '${fmt(values[i * 2])} / ${fmt(values[i * 2 + 1])}',
                  child: InkWell(
                    onTap: () => selectMonth(dates[i]),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (wealth)
                          bar(values[i], green)
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 3,
                            children: [
                              bar(values[i * 2], green),
                              bar(values[i * 2 + 1], coral),
                            ],
                          ),
                        const SizedBox(height: 8),
                        Text(ym(dates[i]).substring(5)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (wealth) line(br(keyMonth), values.last),
    ]);
  }

  List<Widget> reports() {
    final costs = book
        .period(keyMonth)
        .where((r) => ['Compra', 'Despesa'].contains(r['type']));
    return [
      actions([
        FilledButton.icon(
          onPressed: hidden
              ? null
              : () async {
                  message(
                    await download(
                      csv(
                        book.entries.where((r) => r['paid'] != null),
                        book.label,
                      ),
                    ),
                  );
                },
          icon: const Icon(Icons.download),
          label: const Text('Exportar histórico CSV'),
        ),
      ]),
      grid([chart(false), chart(true)]),
      grid([
        panel('Gastos por categoria', [
          for (final c in costs.map((r) => r['cat']).toSet())
            InkWell(
              onTap: () {
                category = c;
                all = false;
                range = null;
                filter = state = low = high = '';
                go(1);
              },
              child: line(c, sum(costs.where((r) => r['cat'] == c))),
            ),
        ]),
        panel('Comparativo · receitas e despesas', [
          for (final p in [
            keyMonth,
            ym(shift(month, -1)),
            month.year.toString(),
            (month.year - 1).toString(),
          ])
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  br(p),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                line('Receitas', book.total(p, true)),
                line('Despesas', book.total(p, false)),
              ],
            ),
        ]),
      ]),
      panel(
        'Histórico realizado',
        book.period(keyMonth).map(movement).toList(),
      ),
    ];
  }
}
