import 'dart:convert';
import 'package:web/web.dart' as web;

Future<String> download(String csv) async {
  (web.HTMLAnchorElement()
        ..href =
            'data:text/csv;charset=utf-8;base64,${base64Encode(utf8.encode('\ufeff$csv'))}'
        ..download = 'smartfinance.csv')
      .click();
  return 'Download solicitado';
}
