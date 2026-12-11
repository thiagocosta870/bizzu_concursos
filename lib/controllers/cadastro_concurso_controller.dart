import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/models/repositories/concurso_repository.dart';
import 'package:bizzu_concursos/models/repositories/edital_repository.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class CadastroConcursoController {
  final ConcursoRepository _repository = ConcursoRepository();
  final EditalRepository _editalRepository = EditalRepository();

  /// Lança [ApiException] em caso de falha de rede/HTTP.
  Future<List<String>> buscarMateriasDaApi() async {
    return await _editalRepository.buscarMateriasDaApi();
  }

  /// Lista de editais normalizada: `{id, orgao, cargo, nivel}` (todos String).
  /// O `id` aceita tanto String (Firestore) quanto numérico legado.
  /// Lança [ApiException] em caso de falha; lista vazia = sem editais.
  Future<List<Map<String, String>>> buscarListaDeEditais() async {
    final brutos = await _editalRepository.buscarListaDeEditais();

    final editais = <Map<String, String>>[];
    for (final e in brutos) {
      final id = e['id']?.toString().trim() ?? '';
      if (id.isEmpty) {
        debugPrint('[CadastroConcurso] Edital ignorado por não ter id: $e');
        continue;
      }
      editais.add({
        'id': id,
        'orgao': _texto(e['orgao']),
        'cargo': _texto(e['cargo']),
        'nivel': _texto(e['nivel']),
      });
    }
    return editais;
  }

  /// Busca e normaliza os detalhes do edital.
  /// Retorno: `{orgao, cargo, dataProva ('dd/MM/yyyy' ou ''), materias}`,
  /// onde `materias` é `List<Map<String, dynamic>>` no formato
  /// `[{nome: String, assuntos: List<String>}]`.
  /// Lança [ApiException] em caso de falha.
  Future<Map<String, dynamic>> buscarEProcessarEdital(String id) async {
    final detalhes = await _editalRepository.buscarDetalhesDoEdital(id);

    return {
      'orgao': _texto(detalhes['orgao']),
      'cargo': _texto(detalhes['cargo']),
      'dataProva': normalizarDataProva(detalhes['dataProva']),
      'materias': normalizarMaterias(detalhes['materias']),
    };
  }

  /// Aceita `yyyy-MM-dd`, `dd/MM/yyyy`, ISO (`yyyy-MM-ddTHH:mm...`),
  /// `DateTime` ou epoch em ms. Retorna `dd/MM/yyyy` ou `''` se inválida.
  String normalizarDataProva(dynamic valor) {
    if (valor == null) return '';
    if (valor is DateTime) return formatarDataParaExibicao(valor);
    if (valor is num) {
      return formatarDataParaExibicao(
        DateTime.fromMillisecondsSinceEpoch(valor.toInt()),
      );
    }

    final texto = valor.toString().trim();
    if (texto.isEmpty) return '';

    // yyyy-MM-dd ou ISO yyyy-MM-ddTHH:mm:ss...
    final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(texto);
    if (iso != null) {
      return _montarData(iso.group(3)!, iso.group(2)!, iso.group(1)!);
    }

    // dd/MM/yyyy
    final br = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(texto);
    if (br != null) {
      return _montarData(br.group(1)!, br.group(2)!, br.group(3)!);
    }

    debugPrint('[CadastroConcurso] dataProva em formato desconhecido: $texto');
    return '';
  }

  String _montarData(String dia, String mes, String ano) {
    final d = int.tryParse(dia) ?? 0;
    final m = int.tryParse(mes) ?? 0;
    if (d < 1 || d > 31 || m < 1 || m > 12) return '';
    return '${dia.padLeft(2, '0')}/${mes.padLeft(2, '0')}/$ano';
  }

  /// Normaliza `materias` vindas da API sem casts inseguros.
  /// Aceita matérias como String ou Map (`nome`/`titulo`) e assuntos como
  /// String ou Map (`nome`/`titulo`). Entradas vazias são ignoradas e
  /// matérias duplicadas têm seus assuntos mesclados.
  List<Map<String, dynamic>> normalizarMaterias(dynamic raw) {
    return agruparAssuntosPorMateria(raw).entries
        .map((e) => <String, dynamic>{'nome': e.key, 'assuntos': e.value})
        .toList();
  }

  /// Mesma normalização de [normalizarMaterias], no formato
  /// `{nomeMateria: [assuntos]}` (ordem de inserção preservada).
  Map<String, List<String>> agruparAssuntosPorMateria(dynamic raw) {
    final porNome = <String, List<String>>{};
    if (raw is! List) return porNome;

    for (final item in raw) {
      final nome = _extrairNome(item);
      if (nome.isEmpty) continue;

      final assuntos = porNome.putIfAbsent(nome, () => <String>[]);
      final listaAssuntos = item is Map ? item['assuntos'] : null;
      if (listaAssuntos is List) {
        for (final assunto in listaAssuntos) {
          final nomeAssunto = _extrairNome(assunto);
          if (nomeAssunto.isNotEmpty && !assuntos.contains(nomeAssunto)) {
            assuntos.add(nomeAssunto);
          }
        }
      }
    }

    return porNome;
  }

  String _extrairNome(dynamic valor) {
    if (valor == null) return '';
    if (valor is Map) {
      return (valor['nome'] ?? valor['titulo'] ?? '').toString().trim();
    }
    return valor.toString().trim();
  }

  String _texto(dynamic valor) => valor?.toString().trim() ?? '';

  String formatarDataParaExibicao(DateTime data) {
    String dia = data.day.toString().padLeft(2, '0');
    String mes = data.month.toString().padLeft(2, '0');
    String ano = data.year.toString();
    return "$dia/$mes/$ano";
  }

  List<String> processarMateriasSalvas(String raw) {
    if (raw.isEmpty) return [];
    String separador = raw.contains('|') ? '|' : ',';
    return raw
        .split(separador)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  /// Converte qualquer erro do fluxo em uma mensagem clara para o usuário.
  String descreverErro(Object erro) {
    if (erro is ApiException) return erro.mensagem;
    if (erro is FirebaseException) {
      switch (erro.code) {
        case 'permission-denied':
          return 'Sem permissão para salvar no banco (permission-denied). '
              'Faça login novamente ou verifique as regras do Firestore.';
        case 'unauthenticated':
          return 'Sessão expirada (unauthenticated). Faça login novamente.';
        case 'unavailable':
          return 'Banco de dados indisponível no momento (unavailable). '
              'Verifique sua conexão e tente novamente.';
        case 'resource-exhausted':
          return 'Limite de operações do Firestore atingido '
              '(resource-exhausted). Tente novamente em alguns minutos.';
        case 'invalid-argument':
          return 'Dados inválidos enviados ao Firestore (invalid-argument): '
              '${erro.message ?? ''}';
        default:
          return 'Erro do Firestore (${erro.code}): ${erro.message ?? ''}';
      }
    }
    return 'Erro inesperado: $erro';
  }

  /// Salva o concurso importado com todos os assuntos.
  /// Lança [FirebaseException] (ou outro erro) em caso de falha; use
  /// [descreverErro] para exibir a mensagem.
  Future<void> salvarConcursoImportado({
    required String nome,
    required String cargo,
    required String dataProva,
    required List<String> materiasSelecionadas,
    required List<dynamic> materiasDaApi,
    required String usuarioId,
  }) async {
    final assuntosPorMateria = agruparAssuntosPorMateria(materiasDaApi);

    await _repository.salvarConcursoEmLote(
      nome: nome,
      cargo: cargo,
      dataProva: dataProva,
      materiasSelecionadas: materiasSelecionadas,
      assuntosPorMateria: assuntosPorMateria,
      usuarioId: usuarioId,
    );

    try {
      await FirebaseAnalytics.instance.logEvent(
        name: 'importar_edital_completo',
      );
    } catch (e) {
      debugPrint('[CadastroConcurso] Falha ao registrar analytics: $e');
    }
  }

  Future<bool> salvarNovoConcurso({
    required String nome,
    required String cargo,
    required String dataProva,
    required String materias,
    required String usuarioId,
  }) async {
    return await _repository.salvarConcurso(
      ConcursoModel(
        nome: nome,
        cargo: cargo,
        dataProva: dataProva,
        materias: materias,
      ),
      usuarioId,
    );
  }

  Future<bool> atualizarConcurso({
    required String id,
    required String nome,
    required String cargo,
    required String dataProva,
    required String materias,
    required String usuarioId,
  }) async {
    return await _repository.atualizarConcurso(
      ConcursoModel(
        id: id,
        nome: nome,
        cargo: cargo,
        dataProva: dataProva,
        materias: materias,
      ),
      usuarioId,
    );
  }
}
