import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';

class MaterialEstudoRepository {
  late final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final FirebaseStorage _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> _colecao(String uid) =>
      _firestore.collection('usuarios').doc(uid).collection('materiais_estudo');

  Stream<List<MaterialEstudoModel>> streamMateriais(String uid) => _colecao(uid)
      .orderBy('criadoEm', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => MaterialEstudoModel.fromMap(doc.data(), doc.id))
            .toList(),
      );

  Future<List<MaterialEstudoModel>> buscarMateriais(String uid) async {
    final snapshot = await _colecao(uid).get();
    return snapshot.docs
        .map((doc) => MaterialEstudoModel.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<void> salvarMaterial(String uid, MaterialEstudoModel material) async {
    await _colecao(uid).add(material.toMap());
  }

  Future<MaterialEstudoModel> salvarAnexo({
    required String uid,
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required AnexoPreparado anexo,
    void Function(double progresso)? aoProgredir,
  }) async {
    final docRef = _colecao(uid).doc();
    final storagePath = AnexoMaterialHelper.caminhoStorage(
      uid,
      docRef.id,
      anexo.nomeArquivo,
    );
    final storageRef = _storage.ref(storagePath);

    final uploadTask = storageRef.putData(
      anexo.bytes,
      SettableMetadata(contentType: anexo.mimeType),
    );

    StreamSubscription<TaskSnapshot>? sub;
    if (aoProgredir != null) {
      sub = uploadTask.snapshotEvents.listen((snapshot) {
        final total = snapshot.totalBytes;
        if (total > 0) {
          aoProgredir((snapshot.bytesTransferred / total).clamp(0.0, 1.0));
        }
      });
    }

    try {
      await uploadTask;
    } finally {
      await sub?.cancel();
    }

    final material = MaterialEstudoModel(
      id: docRef.id,
      materia: materia,
      assunto: assunto,
      concursoId: concursoId,
      titulo: titulo,
      url: '',
      tipo: anexo.tipo,
      origem: MaterialEstudoModel.origemAnexo,
      storagePath: storagePath,
      nomeArquivo: anexo.nomeArquivo,
      tamanhoBytes: anexo.tamanhoBytes,
      mimeType: anexo.mimeType,
      criadoEm: DateTime.now().millisecondsSinceEpoch,
    );

    try {
      await docRef.set(material.toMap());
    } catch (_) {
      try {
        await storageRef.delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Falha ao limpar anexo órfão no Storage: $e');
        }
      }
      rethrow;
    }

    // Grava no cache local (best-effort) para evitar download imediato ao abrir.
    try {
      final arquivoCache = await _arquivoCache(material);
      await arquivoCache.writeAsBytes(anexo.bytes, flush: true);
    } catch (_) {}

    return material;
  }

  Future<File> obterArquivoLocal(MaterialEstudoModel material) async {
    final storagePath = material.storagePath;
    if (!material.isAnexo || storagePath == null || storagePath.isEmpty) {
      throw StateError('Este material não possui um arquivo anexado.');
    }

    final destino = await _arquivoCache(material);
    if (await destino.exists() && await destino.length() > 0) {
      return destino;
    }

    final temporario = File('${destino.path}.tmp');
    try {
      if (await temporario.exists()) {
        await temporario.delete();
      }
      await _storage.ref(storagePath).writeToFile(temporario);
      if (await destino.exists()) {
        await destino.delete();
      }
      return await temporario.rename(destino.path);
    } catch (_) {
      try {
        if (await temporario.exists()) await temporario.delete();
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> removerDoCacheLocal(MaterialEstudoModel material) async {
    try {
      final arquivo = await _arquivoCache(material);
      if (await arquivo.exists()) {
        await arquivo.delete();
      }
    } catch (_) {
      // Cache local é best-effort e não deve impedir exclusão do material.
    }
  }

  Future<File> _arquivoCache(MaterialEstudoModel material) async {
    final tempDir = await getTemporaryDirectory();
    final pastaCache = Directory('${tempDir.path}/materiais_cache');
    if (!await pastaCache.exists()) {
      await pastaCache.create(recursive: true);
    }
    final ext = AnexoMaterialHelper.extensaoParaCache(material);
    final idSeguro = material.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${pastaCache.path}/$idSeguro.$ext');
  }

  Future<void> excluirMaterial(
    String uid,
    MaterialEstudoModel material,
  ) async {
    if (material.isAnexo) {
      final storagePath = material.storagePath;
      if (storagePath != null && storagePath.isNotEmpty) {
        try {
          await _storage.ref(storagePath).delete();
        } on FirebaseException catch (e) {
          if (e.code != 'object-not-found') rethrow;
        }
      }
      await removerDoCacheLocal(material);
    }
    await _colecao(uid).doc(material.id).delete();
  }
}
