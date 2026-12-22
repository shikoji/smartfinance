import 'package:flutter/services.dart';

Future<String> download(String csv) async {
  await Clipboard.setData(ClipboardData(text: csv));
  return 'CSV copiado para a área de transferência';
}
