import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

/// Falha ao se comunicar com a `api-bizzu-concursos`.
///
/// Diferencia "lista realmente vazia" (retorno `[]`) de "falha ao carregar"
/// (exceção com mensagem descritiva).
class ApiException implements Exception {
  final String mensagem;
  final int? statusCode;

  const ApiException(this.mensagem, {this.statusCode});

  @override
  String toString() => mensagem;
}

class EditalRepository {
  static const String _baseUrl = 'https://api-bizzu-concursos.vercel.app';
  static const Duration _timeout = Duration(seconds: 20);
  static const Map<String, String> _headers = {'Accept': 'application/json'};

  /// Faz o GET, valida status HTTP e decodifica o JSON.
  /// Lança [ApiException] em qualquer falha.
  Future<dynamic> _getJson(String path, String descricao) async {
    final uri = Uri.parse('$_baseUrl$path');
    http.Response response;

    try {
      response = await http.get(uri, headers: _headers).timeout(_timeout);
    } on TimeoutException {
      debugPrint('[EditalRepository] Timeout em GET $uri');
      throw ApiException(
        'Tempo esgotado ao carregar $descricao (${_timeout.inSeconds}s). '
        'Verifique sua conexão e tente novamente.',
      );
    } on http.ClientException catch (e) {
      debugPrint('[EditalRepository] Falha de conexão em GET $uri: $e');
      throw ApiException(
        'Sem conexão com o servidor ao carregar $descricao. '
        'Verifique sua internet. (${e.message})',
      );
    } catch (e) {
      debugPrint('[EditalRepository] Erro de rede em GET $uri: $e');
      throw ApiException('Erro de rede ao carregar $descricao: $e');
    }

    if (response.statusCode != 200) {
      debugPrint(
        '[EditalRepository] HTTP ${response.statusCode} em GET $uri: '
        '${response.body}',
      );
      throw ApiException(
        'Falha ao carregar $descricao: o servidor respondeu '
        'HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    try {
      return json.decode(utf8.decode(response.bodyBytes));
    } on FormatException catch (e) {
      debugPrint('[EditalRepository] JSON inválido em GET $uri: $e');
      throw ApiException(
        'Resposta inválida da API ao carregar $descricao (JSON malformado).',
      );
    }
  }

  /// Extrai uma lista do corpo, aceitando `[...]` ou `{ "editais"|"data": [...] }`.
  List<dynamic> _extrairLista(dynamic dados, String descricao) {
    if (dados is List) return dados;
    if (dados is Map) {
      for (final chave in const ['editais', 'materias', 'data', 'items']) {
        final valor = dados[chave];
        if (valor is List) return valor;
      }
    }
    throw ApiException(
      'Formato inesperado da API ao carregar $descricao '
      '(esperava uma lista, recebeu ${dados.runtimeType}).',
    );
  }

  /// Retorna os nomes de matérias. Lista vazia = a API realmente não tem matérias.
  Future<List<String>> buscarMateriasDaApi() async {
    final dados = await _getJson('/materias', 'as matérias');
    final lista = _extrairLista(dados, 'as matérias');

    final nomes = <String>[];
    for (final item in lista) {
      String nome = '';
      if (item is Map) {
        nome = (item['nome'] ?? item['titulo'] ?? '').toString().trim();
      } else if (item != null) {
        nome = item.toString().trim();
      }
      if (nome.isNotEmpty && !nomes.contains(nome)) nomes.add(nome);
    }
    return nomes;
  }

  /// Retorna os editais brutos (mapas). Lista vazia = não há editais publicados.
  Future<List<Map<String, dynamic>>> buscarListaDeEditais() async {
    final dados = await _getJson('/editais', 'a lista de editais');
    final lista = _extrairLista(dados, 'a lista de editais');

    return lista
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Busca os detalhes de um edital. O [id] pode ser um ID String do
  /// Firestore ou um ID numérico legado (convertido para String).
  Future<Map<String, dynamic>> buscarDetalhesDoEdital(String id) async {
    final idLimpo = id.trim();
    if (idLimpo.isEmpty) {
      throw const ApiException('Edital sem identificador válido.');
    }

    final dados = await _getJson(
      '/editais/${Uri.encodeComponent(idLimpo)}',
      'os detalhes do edital',
    );

    if (dados is! Map) {
      throw ApiException(
        'Formato inesperado da API para o edital $idLimpo '
        '(esperava um objeto, recebeu ${dados.runtimeType}).',
      );
    }
    return Map<String, dynamic>.from(dados);
  }
}
