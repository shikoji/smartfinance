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
    if (values.every((v) => v == 0)) {
      return helper(
        wealth ? Icons.timeline : Icons.bar_chart,
        wealth ? 'Evolução do patrimônio' : 'Receitas e despesas',
        wealth
            ? 'Adicione os saldos das contas para acompanhar sua evolução.'
            : 'Com os primeiros lançamentos, você poderá comparar os últimos seis meses.',
      );
    }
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
        child: CustomPaint(
          painter: wealth && !hidden ? _Trend(values) : null,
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
                            const Spacer()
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
      ),
      if (wealth) line(br(keyMonth), values.last),
    ]);
  }

  List<Widget> reports() {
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
        breakdown(Monthly(book, month)),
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

class _Trend extends CustomPainter {
  final List<int> values;
  _Trend(this.values);
  @override
  void paint(Canvas canvas, Size size) {
    final low = values.reduce(min), high = values.reduce(max);
    final points = [
      for (final (i, n) in values.indexed)
        Offset(
          size.width * (i + .5) / values.length,
          low == high ? 50 : 10 + 78 * (high - n) / (high - low),
        ),
    ];
    final curve = Path()..addPolygon(points, false);
    final area = Path.from(curve)
      ..lineTo(points.last.dx, 98)
      ..lineTo(points.first.dx, 98)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x5524c69f), Color(0x0024c69f)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      curve,
      Paint()
        ..color = green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    for (final (i, point) in points.indexed) {
      canvas.drawCircle(
        point,
        4.5,
        Paint()..color = values[i] < 0 ? coral : green,
      );
      canvas.drawCircle(point, 2, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Trend old) => old.values != values;
}
