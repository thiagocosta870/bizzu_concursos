import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:bizzu_concursos/models/repositories/revisao_repository.dart';

class RevisaoController {
  final RevisaoRepository _repository = RevisaoRepository();

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  streamRevisoesPorData(DateTime dataAlvo) {
    final uid = _uid;
    if (uid == null) return Stream.value([]);

    final hoje = DateTime.now();
    final inicioDeHoje = DateTime(
      hoje.year,
      hoje.month,
      hoje.day,
    ).millisecondsSinceEpoch;
    final isHoje =
        dataAlvo.year == hoje.year &&
        dataAlvo.month == hoje.month &&
        dataAlvo.day == hoje.day;

    return _repository.streamRevisoesPorData(uid, dataAlvo).map((snapshot) {
      final revisoes = snapshot.docs.where((doc) {
        if (!isHoje) return true;
        final dados = doc.data();
        final dataAgendada = dados['dataAgendada'] as int;
        return dataAgendada >= inicioDeHoje || dados['concluido'] != true;
      }).toList();

      revisoes.sort((a, b) {
        final aConcluida = a.data()['concluido'] == true;
        final bConcluida = b.data()['concluido'] == true;
        if (aConcluida != bConcluida) return aConcluida ? 1 : -1;
        final aData = a.data()['dataAgendada'] as int;
        final bData = b.data()['dataAgendada'] as int;
        final porData = aData.compareTo(bData);
        return porData != 0 ? porData : a.id.compareTo(b.id);
      });
      return revisoes;
    });
  }

  Future<void> concluirRevisao(String revisaoId) async {
    if (_uid != null) {
      await _repository.marcarComoConcluida(_uid!, revisaoId);
    }
  }

  Future<void> desfazerConclusao(String revisaoId) async {
    if (_uid != null) {
      await _repository.desfazerConclusao(_uid!, revisaoId);
    }
  }

  Future<void> excluirRevisao(String revisaoId) async {
    final uid = _uid;
    if (uid == null) throw StateError('Usuário não autenticado.');
    await _repository.excluirRevisao(uid, revisaoId);
  }
}
