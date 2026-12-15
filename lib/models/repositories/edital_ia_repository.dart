import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'edital_repository.dart';

class EditalIaRepository {
  static const maxPdfBytes = 3200000;
  static const _timeout = Duration(seconds: 120);
  final http.Client _client;
  final Future<String?> Function() _token;

  EditalIaRepository({http.Client? client, Future<String?> Function()? token})
    : _client = client ?? http.Client(),
      _token = token ?? (() async => FirebaseAuth.instance.currentUser?.getIdToken());

  static String codificarPdf(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxPdfBytes) {
      throw const ApiException('Selecione um PDF de até 3,2 MB.');
    }
    return base64Encode(bytes);
  }

  Future<Map<String, dynamic>> buscarCargos(
    String pdfBase64,
    String fileName,
  ) async {
    final dados = await _post('/usuarios/editais/ia/cargos', {
      'pdfBase64': pdfBase64,
      'fileName': fileName,
    });
    if (dados['cargos'] is! List || (dados['cargos'] as List).isEmpty) {
      throw const ApiException('Nenhum cargo foi encontrado neste PDF.');
    }
    return dados;
  }

  Future<Map<String, dynamic>> extrairCargo(
    String pdfBase64,
    String fileName,
    String cargoAlvo,
  ) async {
    final dados = await _post('/usuarios/editais/ia/extrair-cargo', {
      'pdfBase64': pdfBase64,
      'cargoAlvo': cargoAlvo,
      'fileName': fileName,
    });
    if (dados['materias'] is! List || (dados['materias'] as List).isEmpty) {
      throw const ApiException(
        'Nenhuma matéria foi encontrada para este cargo.',
      );
    }
    return dados;
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body,
  ) async {
    final token = await _token();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Sessão expirada. Entre novamente.',
        statusCode: 401,
      );
    }
    late http.Response resposta;
    try {
      resposta = await _client
          .post(
            Uri.parse('${EditalRepository.baseUrl}$path'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('A extração demorou demais. Tente novamente.');
    } on http.ClientException {
      throw const ApiException(
        'Falha de conexão. Verifique sua internet e tente novamente.',
      );
    }
    if (resposta.statusCode == 401) {
      throw const ApiException(
        'Sessão expirada. Entre novamente.',
        statusCode: 401,
      );
    }
    if (resposta.statusCode == 429) {
      throw const ApiException(
        'Limite diário de extrações com IA atingido. Tente novamente amanhã.',
        statusCode: 429,
      );
    }
    if (resposta.statusCode != 200) {
      final mensagemApi = _extrairMensagemErro(resposta.bodyBytes);
      throw ApiException(
        mensagemApi ?? 'Falha na extração (HTTP ${resposta.statusCode}).',
        statusCode: resposta.statusCode,
      );
    }
    try {
      final dados = jsonDecode(utf8.decode(resposta.bodyBytes));
      if (dados is Map<String, dynamic>) return dados;
    } catch (_) {
      // Resposta inválida; sem exibir o corpo, que pode conter dados pessoais.
    }
    throw const ApiException('Resposta inválida da API. Tente novamente.');
  }

  String? _extrairMensagemErro(Uint8List bodyBytes) {
    try {
      final dados = jsonDecode(utf8.decode(bodyBytes, allowMalformed: true));
      if (dados is Map) {
        final bruto = dados['erro'] ?? dados['message'];
        if (bruto is String && bruto.trim().isNotEmpty) {
          return bruto.trim();
        }
      }
    } catch (_) {
      // Corpo não é JSON válido; usa fallback HTTP.
    }
    return null;
  }
}
