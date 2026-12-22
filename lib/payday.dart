part of 'home.dart';

extension _Payday on _Home {
  RecordData? get salary => book
      .of('Mensal')
      .where(
        (r) =>
            r['income'] == true &&
            (r['salary'] == true ||
                r['cat'] == 'Salário' ||
                r['name'].toString().toLowerCase() == 'salário'),
      )
      .firstOrNull;
  Future<void> configure({bool onlyGoal = false}) async {
    if (hidden) {
      message('Mostre os valores para configurar o mês.');
      return;
    }
    final l = book, rev = revision, previous = salary;
    String amount = previous == null ? '' : money(previous['v']).substring(3);
    String reserve = l.profile['savingGoal'] == null
        ? ''
        : money(l.profile['savingGoal']).substring(3);
    final accounts = l.accounts.where((a) => a['type'] != 'Reserva').toList();
    String account = accounts.any((a) => a['id'] == previous?['from'])
        ? previous!['from']
        : 'base';
    var first = previous == null
        ? shift(l.now, 1)
        : DateTime.parse(previous['date']);
    var selectedDate = previous != null;
    int payday = previous?['day'] ?? first.day;
    String error = '';
    final result = await showDialog<List<RecordData>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          void confirm() {
            try {
              final target = reserve.trim().isEmpty ? 0 : cents(reserve);
              if (target < 0) {
                throw 'O valor a guardar não pode ser negativo.';
              }
              final changes = <RecordData>[
                {...l.profile, 'savingGoal': target},
              ];
              if (!onlyGoal) {
                final value = cents(amount);
                if (value <= 0 || !selectedDate) {
                  throw 'Informe o salário líquido e a data do próximo pagamento.';
                }
                if (previous == null &&
                    l.entries.any(
                      (r) =>
                          r['type'] == 'Receita' &&
                          r['date'].startsWith(ym(first)) &&
                          r['cat'] == 'Salário',
                    )) {
                  throw 'Já existe um salário nesse mês. Escolha o próximo pagamento ainda não lançado.';
                }
                changes.add({
                  ...?previous,
                  'id': previous?['id'] ?? widget.store.id(),
                  'name': previous?['name'] ?? 'Salário',
                  'type': 'Mensal',
                  'salary': true,
                  'cat': 'Salário',
                  'date': iso(first),
                  'day': previous == null ? first.day : payday,
                  'from': account,
                  'active': true,
                  'income': true,
                  'v': value,
                });
              }
              Navigator.pop(ctx, changes);
            } catch (e) {
              refresh(() => error = e.toString());
            }
          }

          return AlertDialog(
            title: Text(onlyGoal ? 'Quanto quer guardar?' : 'Meu salário'),
            content: SizedBox(
              width: 410,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    if (!onlyGoal) ...[
                      Text(
                        previous == null
                            ? 'Escolha o próximo salário ainda não registrado. Confirme o recebimento quando cair na conta.'
                            : 'As alterações valem para as próximas ocorrências em aberto. Pagamentos confirmados são preservados.',
                      ),
                      TextFormField(
                        initialValue: amount,
                        decoration: const InputDecoration(
                          labelText: 'Salário líquido mensal',
                          prefixText: 'R\$ ',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (s) => amount = s,
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: account,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Conta de recebimento',
                        ),
                        items: [
                          for (final a in accounts)
                            DropdownMenuItem(
                              value: a['id'] as String,
                              child: Text(a['name']),
                            ),
                        ],
                        onChanged: (s) => account = s!,
                      ),
                      if (previous == null)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final date = await showDatePicker(
                              context: ctx,
                              initialDate: first,
                              firstDate: shift(l.now, 0),
                              lastDate: shift(l.now, 13),
                            );
                            if (date != null && ctx.mounted) {
                              refresh(() {
                                first = date;
                                selectedDate = true;
                              });
                            }
                          },
                          icon: const Icon(Icons.event),
                          label: Text(
                            selectedDate
                                ? 'Primeiro pagamento · ${br(iso(first))}'
                                : 'Escolher próximo pagamento',
                          ),
                        )
                      else
                        DropdownButtonFormField<int>(
                          initialValue: payday,
                          decoration: const InputDecoration(
                            labelText: 'Dia de pagamento',
                          ),
                          items: [
                            for (var i = 1; i <= 31; i++)
                              DropdownMenuItem(value: i, child: Text('Dia $i')),
                          ],
                          onChanged: (i) => payday = i!,
                        ),
                    ],
                    TextFormField(
                      initialValue: reserve,
                      decoration: const InputDecoration(
                        labelText: 'Guardar por mês (opcional)',
                        prefixText: 'R\$ ',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (s) => reserve = s,
                    ),
                    const Text(
                      'O valor a guardar reduz o dinheiro livre. Depósitos em caixinhas e reservas abatem essa meta. Nenhum dinheiro é movido automaticamente.',
                    ),
                    if (error != '')
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(onPressed: confirm, child: const Text('Salvar')),
            ],
          );
        },
      ),
    );
    if (result != null && mounted) {
      await save(result, rev);
    }
  }
}
