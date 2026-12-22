import 'package:cloud_firestore/cloud_firestore.dart';
import 'ledger.dart';

class Store {
  final String uid;
  Store(this.uid);
  late final user = FirebaseFirestore.instance.collection('users').doc(uid);
  late final data = user.collection('finance_v2');
  late final meta = data.doc('_revision');
  String id() => data.doc().id;
  Stream<(List<RecordData>, int)> watch() async* {
    final original =
        (await user.get(const GetOptions(source: Source.server))).data() ?? {};
    final first = await FirebaseFirestore.instance.runTransaction<String>((
      tx,
    ) async {
      final before = (await tx.get(meta)).data();
      if (before != null) {
        return before['start'];
      }
      final date = iso(DateTime.now());
      migrate(original, DateTime.parse(date));
      tx.set(meta, {'id': '_revision', 'start': date, 'revision': 0});
      return date;
    });
    // O documento original fica somente para leitura. As alterações têm precedência por ID.
    final base = migrate(original, DateTime.parse(first));
    await for (final snap in data.snapshots(includeMetadataChanges: true)) {
      if (snap.metadata.hasPendingWrites) {
        continue;
      }
      final all = {
        for (final r in base) r['id']: r,
        for (final d in snap.docs) d.id: d.data(),
      };
      final marker = all.remove('_revision');
      if (marker == null) {
        continue;
      }
      yield (all.values.toList(), marker['revision'] as int);
    }
  }

  Future<void> save(int revision, List<RecordData> changes) =>
      FirebaseFirestore.instance.runTransaction((tx) async {
        if ((await tx.get(meta)).get('revision') != revision) {
          throw 'Dados atualizados em outra janela. Revise e tente novamente.';
        }
        for (final r in changes) {
          tx.set(data.doc(r['id']), r);
        }
        tx.update(meta, {'revision': revision + 1});
      });
}
