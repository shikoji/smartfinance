part of 'home.dart';

extension _Editor on _Home {
  Future<void> edit(
    String type, {
    RecordData? old,
    String? source,
    String? dest,
    bool confirmIncome = false,
  }) async {
    if (hidden && old != null) {
      message('Mostre os valores antes de editar.');
      return;
    }
    final l = book, rev = revision;
    final account = banks.contains(type),
        move = type == 'Transferência',
        monthly = type == 'Mensal',
        purchaseMode = type == 'Compra',
        card = type == 'Cartão',
        goal = type == 'Meta',
        ordinary = ['Receita', 'Despesa'].contains(type),
        bill = type == 'Fatura',
        category = type == 'Categoria',
        simulation = type == 'Simular compra',
        note = type == 'Anotação';
    final dated = ordinary || monthly || goal || purchaseMode;
    final accounts = {
      for (final a in l.accounts) a['id'] as String: a['name'] as String,
    };
    if (move && source == null && dest == null && accounts.length < 2) {
      message('Cadastre outra conta ou carteira antes de transferir.');
      go(2);
      return;
    }
    final expense = type == 'Despesa';
    final methods = [
      'Pix',
      'Débito',
      'Dinheiro',
      if (old == null) 'Crédito',
      if (old != null && old['method'] == null) 'Não informado',
    ];
    final recent = l.entries
        .where(
          (r) =>
              r['type'] == 'Despesa' &&
              r['paid'] != null &&
              accounts.containsKey(r['from']),
        )
        .firstOrNull;
    String method = old != null
        ? (old['method'] ?? 'Não informado')
        : recent?['method'] ?? 'Pix';
    if (!methods.contains(method)) {
      method = 'Pix';
    }
    String? selectedCard =
        l.entries.where((r) => r['type'] == 'Compra').firstOrNull?['from'] ??
        l.cards.firstOrNull?['id'];
    bool manualCat = old != null;
    final cats = <String>{
      ...List<String>.from(l.profile['categories']),
      if (old?['cat'] != null) old!['cat'],
      'Outros',
      if (type == 'Receita') 'Salário',
    };
    String name =
            old?['name'] ?? (note ? l.profile['notes'][ym(month)] ?? '' : ''),
        value = old == null
            ? ''
            : money(old['v']).replaceAll(RegExp(r'[^0-9,-]'), ''),
        cat = old?['cat'] ?? 'Outros';
    String from =
            old?['from'] ??
            source ??
            (expense ? (recent?['from']) : null) ??
            'base',
        to =
            dest ??
            accounts.keys.firstWhere((k) => k != from, orElse: () => 'base');
    String count = '1',
        close = '1',
        due = '10',
        kind = monthly
            ? (old?['income'] == true ? 'Receita' : 'Despesa')
            : type;
    var date = old != null
        ? DateTime.parse(old['date'])
        : goal
        ? shift(l.now, 6)
        : ordinary || monthly
        ? (ym(month) == ym(l.now) ? l.now : month)
        : l.now;
    bool paid = old != null
        ? old['paid'] != null
        : iso(date).compareTo(l.today) <= 0;
    if (confirmIncome) {
      paid = true;
      date = l.now;
    }
    String error = '';
    final id = old?['id'] ?? widget.store.id();
    final result = await showDialog<List<RecordData>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) {
          final credit = purchaseMode || expense && method == 'Crédito';
          void describe(String s) {
            name = s;
            if (!manualCat && (expense || purchaseMode)) {
              final last = l.entries
                  .where(
                    (r) =>
                        ['Compra', 'Despesa'].contains(r['type']) &&
                        r['name'].toString().split(' · ').first.toLowerCase() ==
                            s.trim().toLowerCase(),
                  )
                  .firstOrNull;
              final suggested = last?['cat'] ?? 'Outros';
              if (suggested != cat) {
                change(() {
                  cats.add(suggested);
                  cat = suggested;
                });
              }
            }
          }

          Widget field(
            String label,
            String initial,
            ValueChanged<String> update, {
            bool number = false,
          }) => TextFormField(
            key: ValueKey(label),
            autofocus: expense && number && label != 'Parcelas' && old == null,
            initialValue: initial,
            decoration: InputDecoration(labelText: label),
            keyboardType: number
                ? const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  )
                : TextInputType.text,
            onChanged: update,
          );
          Widget select(
            String title,
            String current,
            Map<String, String> items,
            ValueChanged<String> update,
          ) => DropdownButtonFormField<String>(
            key: ValueKey('$title$current'),
            initialValue: current,
            isExpanded: true,
            decoration: InputDecoration(labelText: title),
            items: items.entries
                .map(
                  (e) => DropdownMenuItem(
                    value: e.key,
                    child: Text(e.value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (s) => change(() => update(s!)),
          );
          int integer(String s, int max) {
            final n = int.tryParse(s);
            if (n == null || n < 1 || n > max) {
              throw 'Escolha um número entre 1 e $max.';
            }
            return n;
          }

          void confirm() {
            try {
              name = name.trim();
              if (!move &&
                  !bill &&
                  !simulation &&
                  name.isEmpty &&
                  !note &&
                  !expense) {
                throw 'Preencha o nome.';
              }
              void done(List<RecordData> changes) =>
                  Navigator.pop(ctx, changes);
              if (note) {
                done([
                  {
                    ...l.profile,
                    'notes': {...l.profile['notes'], ym(month): name},
                  },
                ]);
                return;
              }
              if (category) {
                cats.add(name);
                done([
                  {...l.profile, 'categories': cats.toList()},
                ]);
                return;
              }
              final v = cents(value);
              if (!account && v <= 0) {
                throw 'Informe um valor positivo.';
              }
              if (simulation) {
                change(
                  () => error =
                      'Saldo após a compra em ${br(ym(month))} · ${fmt(projected - v)}',
                );
                return;
              }
              if (expense && name.isEmpty) {
                name = cat == 'Outros' ? 'Gasto' : cat;
              }
              if (credit) {
                if (date.isAfter(l.now)) {
                  throw 'Selecione a data de uma compra já realizada.';
                }
                if (l.cards.isEmpty) {
                  throw 'Cadastre um cartão em Cartões para usar crédito.';
                }
                final c = l.cards.firstWhere(
                  (c) => c['id'] == (purchaseMode ? from : selectedCard),
                );
                if (v > l.balance(c)) {
                  throw 'Limite insuficiente.';
                }
                done(purchase(c, id, name, cat, v, date, integer(count, 120)));
                return;
              }
              if (move && from == to) {
                throw 'Escolha contas diferentes.';
              }
              if (move &&
                  v >
                      l.balance(
                        [
                          ...l.accounts,
                          ...l.goals,
                        ].firstWhere((r) => r['id'] == from),
                      )) {
                throw 'Saldo insuficiente na origem.';
              }
              if (ordinary && paid && iso(date).compareTo(l.today) > 0) {
                throw 'Para datas futuras, deixe pendente.';
              }
              if (ordinary &&
                  old?['key'] != null &&
                  ym(date) != old!['date'].substring(0, 7)) {
                throw 'Mantenha o mês da recorrência.';
              }
              done([
                {
                  ...?old,
                  'id': bill ? widget.store.id() : id,
                  'type': type,
                  if (expense && method != 'Não informado') 'method': method,
                  'created':
                      old?['created'] ?? DateTime.now().millisecondsSinceEpoch,
                  'name': move ? '${l.label(from)} → ${l.label(to)}' : name,
                  'v': v,
                  'date': dated
                      ? iso(date)
                      : bill || account && old != null
                      ? old!['date']
                      : l.today,
                  if (card) ...{
                    'due': integer(due, 31),
                    'close': integer(close, 31),
                  },
                  if (monthly) ...{
                    'active': true,
                    'income': kind == 'Receita',
                    'day': date.day,
                  },
                  if (ordinary || monthly) 'cat': cat,
                  if (move) 'to': to,
                  if (ordinary || monthly || bill || move) 'from': from,
                  if (move || bill || ordinary)
                    'paid': move || bill
                        ? l.today
                        : paid
                        ? (old == null || old['date'] != iso(date)
                              ? iso(date)
                              : old['paid'] ?? l.today)
                        : null,
                },
              ]);
            } catch (e) {
              change(() => error = e.toString());
            }
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            contentPadding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
            title: Text(bill ? 'Pagar ${old!['name']}' : type),
            content: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    if (expense)
                      TextFormField(
                        initialValue: value,
                        autofocus: old == null,
                        onChanged: (s) => value = s,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: const InputDecoration(
                          prefixText: 'R\$ ',
                          hintText: '0,00',
                          labelText: 'Valor',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    if (!move && !bill && !simulation)
                      field(
                        note
                            ? 'Nota do mês'
                            : ordinary || purchaseMode
                            ? expense
                                  ? 'Descrição (opcional)'
                                  : 'Descrição'
                            : 'Nome',
                        name,
                        describe,
                      ),
                    if (!category && !note && !bill && !expense)
                      field(
                        goal
                            ? 'Objetivo (R\$)'
                            : card
                            ? 'Limite (R\$)'
                            : account
                            ? 'Saldo inicial (R\$)'
                            : 'Valor (R\$)',
                        value,
                        (s) => value = s,
                        number: true,
                      ),
                    if (bill) Text(fmt(old!['v'])),
                    if (monthly)
                      select('Repetir todo mês', kind, {
                        'Receita': 'Receita',
                        'Despesa': 'Despesa',
                      }, (s) => kind = s),
                    if (ordinary || monthly || purchaseMode)
                      select('Categoria', cat, {for (final c in cats) c: c}, (
                        s,
                      ) {
                        manualCat = true;
                        cat = s;
                      }),
                    if (expense) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final label in methods)
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              labelPadding: EdgeInsets.zero,
                              showCheckmark: false,
                              label: Text(label),
                              selected: label == method,
                              onSelected: (_) => change(() {
                                method = label;
                                if (old == null) {
                                  final previous = l.entries
                                      .where(
                                        (r) =>
                                            r['type'] == 'Despesa' &&
                                            r['method'] == label &&
                                            accounts.containsKey(r['from']),
                                      )
                                      .firstOrNull;
                                  from =
                                      previous?['from'] ??
                                      l.accounts
                                          .where(
                                            (a) =>
                                                a['type'] ==
                                                (label == 'Dinheiro'
                                                    ? 'Carteira'
                                                    : 'Banco'),
                                          )
                                          .firstOrNull?['id'] ??
                                      from;
                                }
                              }),
                            ),
                        ],
                      ),
                      if (credit && l.cards.isEmpty)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            go(4);
                          },
                          child: const Text(
                            'Ir para Cartões e cadastrar cartão',
                          ),
                        ),
                      if (credit && l.cards.isNotEmpty)
                        select('Cartão', selectedCard!, {
                          for (final c in l.cards)
                            c['id'] as String: c['name'] as String,
                        }, (s) => selectedCard = s),
                    ],
                    if (ordinary && !credit ||
                        monthly ||
                        bill ||
                        move && source == null)
                      select(move ? 'Origem' : 'Conta', from, accounts, (s) {
                        from = s;
                        if (move && dest == null && from == to) {
                          to = accounts.keys.firstWhere((k) => k != from);
                        }
                      }),
                    if (move && dest == null)
                      select(
                        'Destino',
                        to,
                        {...accounts}..remove(from),
                        (s) => to = s,
                      ),
                    if (card) ...[
                      field(
                        'Dia de fechamento',
                        close,
                        (s) => close = s,
                        number: true,
                      ),
                      field(
                        'Dia do vencimento',
                        due,
                        (s) => due = s,
                        number: true,
                      ),
                    ],
                    if (credit)
                      field('Parcelas', count, (s) => count = s, number: true),
                    if (dated)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          '${goal
                              ? "Prazo"
                              : monthly
                              ? "Primeiro vencimento"
                              : "Data"} · ${br(iso(date))}',
                        ),
                        onPressed: () async {
                          final chosen = await showDatePicker(
                            context: ctx,
                            initialDate: date,
                            firstDate: DateTime(1900),
                            lastDate: purchaseMode ? l.now : DateTime(2200),
                          );
                          if (chosen != null && ctx.mounted) {
                            change(() {
                              date = chosen;
                              if (chosen.isAfter(l.now)) {
                                paid = false;
                              }
                            });
                          }
                        },
                      ),
                    if (ordinary && !credit)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(kind == 'Receita' ? 'Recebido' : 'Pago'),
                        value: paid,
                        onChanged: (v) => change(() => paid = v),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              if (error.isNotEmpty)
                SizedBox(
                  width: 390,
                  child: Text(
                    error,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: confirm,
                child: Text(
                  simulation
                      ? 'Simular'
                      : bill
                      ? 'Pagar'
                      : 'Salvar',
                ),
              ),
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
