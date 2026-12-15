import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';

class PerfilRepository {
  late final FirebaseFirestore _db = FirebaseFirestore.instance;
  late final FirebaseStorage _storage = FirebaseStorage.instance;
  static const _limiteLote = 400;

  Future<void> atualizarNome(String uid, String nome) => _db
      .collection('usuarios')
      .doc(uid)
      .set({'nome': nome}, SetOptions(merge: true));

  Future<void> excluirArquivosUsuario(String uid) async {
    await _apagarPastaStorage(_storage.ref('usuarios/$uid/materiais'));
    await _apagarPastaStorage(_storage.ref('usuarios/$uid/suporte'));
    try {
      final tempDir = await getTemporaryDirectory();
      final pastaCache = Directory('${tempDir.path}/materiais_cache');
      if (await pastaCache.exists()) {
        await pastaCache.delete(recursive: true);
      }
    } catch (_) {
      // Cache local é best-effort.
    }
  }

  Future<void> _apagarPastaStorage(Reference pasta) async {
    String? pageToken;
    do {
      ListResult pagina;
      try {
        pagina = await pasta.list(
          ListOptions(maxResults: 100, pageToken: pageToken),
        );
      } on FirebaseException catch (e) {
        if (e.code == 'object-not-found') return;
        rethrow;
      }

      for (final item in pagina.items) {
        try {
          await item.delete();
        } on FirebaseException catch (e) {
          if (e.code != 'object-not-found') rethrow;
        }
      }

      for (final subpasta in pagina.prefixes) {
        await _apagarPastaStorage(subpasta);
      }

      pageToken = pagina.nextPageToken;
    } while (pageToken != null);
  }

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
