# SmartFinance 2

Aplicativo Flutter em português brasileiro com Firebase Authentication por e-mail e senha e Cloud Firestore. O destino validado foi a Web com Flutter 3.44.4 e Dart 3.12.2.

## Execução local

```sh
flutter pub get
flutter analyze
flutter test
flutter build web
flutter run -d chrome
```

A configuração original em `lib/firebase_options.dart` aponta para `smartfinance-1dc0a`. O aplicativo usa o Firebase configurado inclusive em execução local. Para homologar com dados isolados, use uma cópia do projeto e configure um Firebase separado com FlutterFire antes de abrir o app. Habilite e-mail e senha, crie o Firestore e autorize o domínio do site no Authentication.

## Publicação e migração

1. Exporte uma cópia do Firestore e das regras vigentes. Compare as regras locais com as publicadas. O arquivo fornecido bloqueia todas as coleções sem permissão explícita. Preserve as regras necessárias a outros serviços se o projeto for compartilhado.
2. Valide a migração em homologação com uma cópia autorizada dos dados. Confira saldo inicial, lançamentos, notas, recorrências e valor acumulado das metas. IDs repetidos ou datas inválidas exigem revisão do original. A leitura interrompe a migração nesses casos.
3. Coordene a troca de versão. As regras tornam `users/{uid}` somente leitura para o titular. Clientes antigos deixam de salvar. Aplique as regras com acesso administrativo ao projeto correto.

```sh
firebase deploy --only firestore:rules --project smartfinance-1dc0a
```

4. Publique o conteúdo de `build/web` em HTTPS na raiz do domínio. Para GitHub Pages no caminho /smartfinance/, o workflow incluído recompila com a base apropriada. O workflow é acionado por push em main e não publica regras.
5. Verifique login existente, gravação, recarga e isolamento com dois usuários de homologação. O primeiro acesso grava a data de corte e a revisão em `users/{uid}/finance_v2/_revision`. A conta de autenticação mantém o UID. A sessão precisa de conexão. O aplicativo lê o documento original e aplica as alterações por ID na subcoleção. Não apague o documento original. As exclusões deixam marcadores para impedir que itens antigos reapareçam. A transação verifica a revisão e rejeita gravações concorrentes desatualizadas.
6. Para reverter, interrompa gravações e salve também a subcoleção v2. A versão antiga desconhece as mudanças novas. Reconcilie essas alterações antes de restaurar a versão e as regras anteriores. Nenhum comando de publicação faz parte dos testes.

## Convenções financeiras

- A conta principal recebe o saldo inicial legado. Em Contas, edite esse saldo ou cadastre bancos, carteiras e reservas. Entradas em reais usam vírgula decimal. O modelo novo armazena centavos inteiros. Valores legados em reais são arredondados na leitura.
- Sem situação no modelo antigo, registros até a data de corte são considerados pagos e os posteriores ficam pendentes. Revise esses estados no Extrato. A data do extrato representa o lançamento ou vencimento. Relatórios de caixa usam a data de liquidação.
- O disponível soma bancos e carteiras. As reservas e caixinhas ficam separadas. O patrimônio soma esses ativos e desconta compras de cartão ainda em aberto. Transferências internas não entram no resultado. Movimentações antigas marcadas com meta já fazem parte do saldo guardado e são excluídas das receitas e despesas.
- A previsão inclui pendências até o fim do mês, inclusive atrasos. Faturas em aberto reduzem a projeção da conta principal até a escolha da conta no pagamento. O simulador calcula o efeito de uma compra à vista sem salvar.
- Recorrências são calculadas por mês até o mês seguinte ao horizonte exibido. Para liquidar uma ocorrência, abra o lançamento e marque Pago ou Recebido. Não há tarefa em segundo plano. As análises e alertas aparecem no aplicativo.
- O total da compra conta como despesa na compra. O fechamento inicia o ciclo seguinte. As parcelas recebem os centavos restantes na ordem de vencimento e comprometem o limite. O pagamento integral da fatura baixa a dívida, sem outra despesa. Confirme as convenções de fechamento do emissor.
- Toque nas barras para navegar entre meses. O CSV contém o histórico realizado, incluindo transferências e pagamentos identificados por tipo. No navegador é baixado como arquivo. Em plataformas nativas vai para a área de transferência.

## Estrutura e testes

A autenticação e o tema estão em main.dart. A persistência está em store.dart e as regras financeiras em ledger.dart. home.dart contém a navegação e as telas. editor.dart cuida dos formulários e reports.dart dos gráficos e relatórios.

Os testes em test/ usam dados locais descartáveis. Os testes de interface usam um repositório em memória. Para repetir as verificações de isolamento com o emulador oficial do Firestore 1.19.8, execute em dois terminais a partir da raiz.

```sh
java -jar cloud-firestore-emulator-v1.19.8.jar --host 127.0.0.1 --port 8787 --project_id demo-smart --rules firestore.rules
python3 tool/rules_test.py
```

O script fala apenas com 127.0.0.1. Não há testes de login ou migração contra o projeto em produção. A aplicação mantém todo o histórico do titular em memória. Para históricos muito extensos, avalie paginação e agregações antes de ampliar o uso.
