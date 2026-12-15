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
  }) => salvarAnexos(
    uid: uid,
    materia: materia,
    assunto: assunto,
    concursoId: concursoId,
    titulo: titulo,
    anexos: [anexo],
    aoProgredir: aoProgredir,
  );

  Future<MaterialEstudoModel> salvarAnexos({
    required String uid,
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required List<AnexoPreparado> anexos,
    void Function(double progresso)? aoProgredir,
  }) async {
    if (anexos.isEmpty) {
      throw const FormatException('Selecione pelo menos um arquivo.');
    }

    final docRef = _colecao(uid).doc();
    final totalBytesGeral = anexos.fold<int>(
      0,
      (soma, item) => soma + item.tamanhoBytes,
    );
    var bytesConcluidos = 0;

    final refsEnviados = <Reference>[];
    final itensSalvos = <MaterialAnexoItem>[];

    try {
      for (var i = 0; i < anexos.length; i++) {
        final anexo = anexos[i];
        final nomeSanitizado = AnexoMaterialHelper.sanitizarNomeArquivo(
          anexo.nomeArquivo,
        );
        final storagePath = anexos.length == 1
            ? 'usuarios/$uid/materiais/${docRef.id}_$nomeSanitizado'
            : 'usuarios/$uid/materiais/${docRef.id}_${i}_$nomeSanitizado';
        final storageRef = _storage.ref(storagePath);

        final uploadTask = storageRef.putData(
          anexo.bytes,
          SettableMetadata(contentType: anexo.mimeType),
        );

        StreamSubscription<TaskSnapshot>? sub;
        if (aoProgredir != null) {
          sub = uploadTask.snapshotEvents.listen((snapshot) {
            if (totalBytesGeral > 0) {
              final enviado = bytesConcluidos + snapshot.bytesTransferred;
              aoProgredir((enviado / totalBytesGeral).clamp(0.0, 1.0));
            }
          });
        }

        try {
          await uploadTask;
        } finally {
          await sub?.cancel();
        }

        refsEnviados.add(storageRef);
        bytesConcluidos += anexo.tamanhoBytes;
        itensSalvos.add(
          MaterialAnexoItem(
            storagePath: storagePath,
            nomeArquivo: anexo.nomeArquivo,
            tamanhoBytes: anexo.tamanhoBytes,
            mimeType: anexo.mimeType,
          ),
        );
      }

      final primeiro = itensSalvos.first;
      final material = MaterialEstudoModel(
        id: docRef.id,
        materia: materia,
        assunto: assunto,
        concursoId: concursoId,
        titulo: titulo,
        url: '',
        tipo: anexos.first.tipo,
        origem: MaterialEstudoModel.origemAnexo,
        storagePath: primeiro.storagePath,
        nomeArquivo: primeiro.nomeArquivo,
        tamanhoBytes: totalBytesGeral,
        mimeType: primeiro.mimeType,
        anexos: itensSalvos.length > 1 ? itensSalvos : const [],
        criadoEm: DateTime.now().millisecondsSinceEpoch,
      );

      await docRef.set(material.toMap());

      // Grava no cache local (best-effort) para evitar download imediato ao abrir.
      for (var i = 0; i < anexos.length; i++) {
        try {
          final arquivoCache = await _arquivoCachePorIndice(
            material,
            itensSalvos[i],
            i,
            multiplos: itensSalvos.length > 1,
          );
          await arquivoCache.writeAsBytes(anexos[i].bytes, flush: true);
        } catch (_) {}
      }

      return material;
    } catch (_) {
      for (final ref in refsEnviados) {
        try {
          await ref.delete();
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Falha ao limpar anexo órfão no Storage: $e');
          }
        }
      }
      rethrow;
    }
  }

  Future<File> obterArquivoLocal(MaterialEstudoModel material) async {
    final arquivos = await obterArquivosLocais(material);
    return arquivos.first;
  }

  Future<List<File>> obterArquivosLocais(MaterialEstudoModel material) async {
    final itens = material.todosAnexos;
    if (!material.isAnexo || itens.isEmpty) {
      throw StateError('Este material não possui um arquivo anexado.');
    }

    final multiplos = itens.length > 1;
    final resultado = <File>[];
    for (var i = 0; i < itens.length; i++) {
      final item = itens[i];
      final destino = await _arquivoCachePorIndice(
        material,
        item,
        i,
        multiplos: multiplos,
      );
      if (await destino.exists() && await destino.length() > 0) {
        resultado.add(destino);
        continue;
      }

      final temporario = File('${destino.path}.tmp');
      try {
        if (await temporario.exists()) {
          await temporario.delete();
        }
        await _storage.ref(item.storagePath).writeToFile(temporario);
        if (await destino.exists()) {
          await destino.delete();
        }
        resultado.add(await temporario.rename(destino.path));
      } catch (_) {
        try {
          if (await temporario.exists()) await temporario.delete();
        } catch (_) {}
        rethrow;
      }
    }
    return resultado;
  }

  Future<void> removerDoCacheLocal(MaterialEstudoModel material) async {
    try {
      final itens = material.todosAnexos;
      final multiplos = itens.length > 1;
      for (var i = 0; i < itens.length; i++) {
        final arquivo = await _arquivoCachePorIndice(
          material,
          itens[i],
          i,
          multiplos: multiplos,
        );
        if (await arquivo.exists()) {
          await arquivo.delete();
        }
      }
      // Remove também eventual arquivo de cache no formato simples legado.
      final simples = await _arquivoCacheSimples(material);
      if (await simples.exists()) {
        await simples.delete();
      }
    } catch (_) {
      // Cache local é best-effort e não deve impedir exclusão do material.
    }
  }

  Future<Directory> _pastaCache() async {
    final tempDir = await getTemporaryDirectory();
    final pastaCache = Directory('${tempDir.path}/materiais_cache');
    if (!await pastaCache.exists()) {
      await pastaCache.create(recursive: true);
    }
    return pastaCache;
  }

  Future<File> _arquivoCacheSimples(MaterialEstudoModel material) async {
    final pasta = await _pastaCache();
    final ext = AnexoMaterialHelper.extensaoParaCache(material);
    final idSeguro = material.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${pasta.path}/$idSeguro.$ext');
  }

  Future<File> _arquivoCachePorIndice(
    MaterialEstudoModel material,
    MaterialAnexoItem item,
    int indice, {
    required bool multiplos,
  }) async {
    final pasta = await _pastaCache();
    final ext = AnexoMaterialHelper.extensaoParaCacheAnexo(
      item,
      tipoFallback: material.tipo,
    );
    final idSeguro = material.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final sufixo = multiplos ? '_$indice' : '';
    return File('${pasta.path}/$idSeguro$sufixo.$ext');
  }

  Future<void> excluirMaterial(
    String uid,
    MaterialEstudoModel material,
  ) async {
    if (material.isAnexo) {
      final caminhos = <String>{
        for (final item in material.todosAnexos)
          if (item.storagePath.isNotEmpty) item.storagePath,
        if (material.storagePath != null && material.storagePath!.isNotEmpty)
          material.storagePath!,
      };
      for (final caminho in caminhos) {
        try {
          await _storage.ref(caminho).delete();
        } on FirebaseException catch (e) {
          if (e.code != 'object-not-found') rethrow;
        }
      }
      await removerDoCacheLocal(material);
    }
    await _colecao(uid).doc(material.id).delete();
  }
}
