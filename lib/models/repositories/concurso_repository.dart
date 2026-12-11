import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'dart:math';
import 'package:flutter/foundation.dart';

class ConcursoRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<ConcursoModel>> buscarConcursos(
    String usuarioId, {
    bool relancarErro = false,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('usuarios')
          .doc(usuarioId)
          .collection('concursos')
          .get();

      // Um documento malformado não derruba a lista inteira.
      final concursos = <ConcursoModel>[];
      for (final doc in snapshot.docs) {
        try {
          concursos.add(ConcursoModel.fromMap(doc.data(), doc.id));
        } catch (e, st) {
          if (kDebugMode) {
            debugPrint(
              'Concurso ${doc.id} ignorado (dados inválidos): $e\n$st',
            );
          }
        }
      }
      return concursos;
    } catch (e) {
      if (kDebugMode) debugPrint('Erro ao buscar concursos: $e');
      if (relancarErro) rethrow;
      return [];
    }
  }

  Future<bool> salvarConcurso(ConcursoModel concurso, String usuarioId) async {
    try {
      await _firestore
          .collection('usuarios')
          .doc(usuarioId)
          .collection('concursos')
          .add(concurso.toMap());
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Erro ao salvar: $e');
      return false;
    }
  }

  Future<bool> atualizarConcurso(
    ConcursoModel concurso,
    String usuarioId,
  ) async {
    try {
      await _firestore
          .collection('usuarios')
          .doc(usuarioId)
          .collection('concursos')
          .doc(concurso.id)
          .update(concurso.toMap());
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Erro ao atualizar: $e');
      return false;
    }
  }

  Future<bool> excluirConcurso(String usuarioId, String concursoId) async {
    try {
      await _firestore
          .collection('usuarios')
          .doc(usuarioId)
          .collection('concursos')
          .doc(concursoId)
          .delete();
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Erro ao excluir: $e');
      return false;
    }
  }

  /// Máximo de operações por WriteBatch (limite do Firestore é 500).
  static const int limiteOperacoesPorLote = 400;

  /// Grava o concurso e seus assuntos em lotes sequenciais de até
  /// [limiteOperacoesPorLote] operações. O documento do concurso vai no
  /// primeiro lote. Retorna o ID do concurso criado.
  ///
  /// Em caso de falha, tenta remover o que já foi gravado (best-effort) e
  /// relança o erro original (ex.: [FirebaseException] `permission-denied`).
  Future<String> salvarConcursoEmLote({
    required String nome,
    required String cargo,
    required String dataProva,
    required List<String> materiasSelecionadas,
    required Map<String, List<String>> assuntosPorMateria,
    required String usuarioId,
  }) async {
    final concursoRef = _firestore
        .collection('usuarios')
        .doc(usuarioId)
        .collection('concursos')
        .doc();

    final agora = DateTime.now().millisecondsSinceEpoch;

    final operacoes =
        <(DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)>[
          (
            concursoRef,
            {
              'id': concursoRef.id,
              'nome': nome,
              'cargo': cargo,
              'dataProva': dataProva,
              'materias': materiasSelecionadas.join('|'),
            },
          ),
        ];

    for (final nomeMateria in materiasSelecionadas) {
      for (final nomeAssunto
          in assuntosPorMateria[nomeMateria] ?? const <String>[]) {
        operacoes.add((
          concursoRef.collection('assuntos').doc(),
          {
            'materia': nomeMateria,
            'nome': nomeAssunto,
            'concluido': false,
            'criadoEm': agora,
          },
        ));
      }
    }

    final totalLotes = (operacoes.length / limiteOperacoesPorLote).ceil();
    int operacoesConfirmadas = 0;

    try {
      for (
        int inicio = 0;
        inicio < operacoes.length;
        inicio += limiteOperacoesPorLote
      ) {
        final fim = min(inicio + limiteOperacoesPorLote, operacoes.length);
        final batch = _firestore.batch();
        for (final (ref, dados) in operacoes.sublist(inicio, fim)) {
          batch.set(ref, dados);
        }
        await batch.commit();
        operacoesConfirmadas = fim;
        if (kDebugMode) {
          debugPrint(
            'Concurso ${concursoRef.id}: lote '
            '${inicio ~/ limiteOperacoesPorLote + 1}/$totalLotes gravado '
            '($fim/${operacoes.length} operações).',
          );
        }
      }
      return concursoRef.id;
    } catch (e, st) {
      final codigo = e is FirebaseException ? ' [${e.code}]' : '';
      if (kDebugMode) {
        debugPrint(
          'Erro no Batch Write do Concurso ${concursoRef.id}$codigo após '
          '$operacoesConfirmadas/${operacoes.length} operações: $e\n$st',
        );
      }
      if (operacoesConfirmadas > 0) {
        await _desfazerGravacaoParcial(
          operacoes
              .sublist(0, operacoesConfirmadas)
              .map((op) => op.$1)
              .toList(),
        );
      }
      rethrow;
    }
  }

  /// Remove (best-effort) documentos gravados antes de uma falha, para não
  /// deixar um concurso pela metade.
  Future<void> _desfazerGravacaoParcial(
    List<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
    try {
      for (
        int inicio = 0;
        inicio < refs.length;
        inicio += limiteOperacoesPorLote
      ) {
        final fim = min(inicio + limiteOperacoesPorLote, refs.length);
        final batch = _firestore.batch();
        for (final ref in refs.sublist(inicio, fim)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      if (kDebugMode) {
        debugPrint('Gravação parcial desfeita (${refs.length} documentos).');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Falha ao desfazer gravação parcial: $e');
    }
  }
}
