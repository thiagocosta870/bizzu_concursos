import 'package:cloud_firestore/cloud_firestore.dart';

class PerfilRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const _limiteLote = 400;

  Future<void> atualizarNome(String uid, String nome) => _db
      .collection('usuarios')
      .doc(uid)
      .set({'nome': nome}, SetOptions(merge: true));

  Future<void> excluirDadosUsuario(String uid) async {
    final usuario = _db.collection('usuarios').doc(uid);
    final concursos = usuario.collection('concursos');

    while (true) {
      final pagina = await concursos.limit(_limiteLote).get();
      if (pagina.docs.isEmpty) break;
      for (final concurso in pagina.docs) {
        await _apagarColecao(concurso.reference.collection('assuntos'));
      }
      final lote = _db.batch();
      for (final concurso in pagina.docs) {
        lote.delete(concurso.reference);
      }
      await lote.commit();
    }

    for (final nome in const [
      'historico_estudos',
      'revisoes',
      'materiais_estudo',
      'notificacoes',
    ]) {
      await _apagarColecao(usuario.collection(nome));
    }
    // O token FCM também é removido ao apagar o documento raiz.
    await usuario.delete();
  }

  Future<void> _apagarColecao(
    CollectionReference<Map<String, dynamic>> colecao,
  ) async {
    while (true) {
      final pagina = await colecao.limit(_limiteLote).get();
      if (pagina.docs.isEmpty) return;
      final lote = _db.batch();
      for (final documento in pagina.docs) {
        lote.delete(documento.reference);
      }
      await lote.commit();
    }
  }
}
