import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/repositories/edital_repository.dart';
import 'package:bizzu_concursos/models/suporte_chamado_model.dart';

class SuporteRepository {
  static const int maxImagensPorEnvio = 4;
  static const Duration _timeout = Duration(seconds: 30);

  final http.Client _client;
  final Future<String?> Function() _token;
  final String? Function() _uid;
  FirebaseStorage? _storageInjected;

  SuporteRepository({
    http.Client? client,
    Future<String?> Function()? token,
    String? Function()? uid,
    FirebaseStorage? storage,
  }) : _client = client ?? http.Client(),
       _token =
           token ?? (() async => FirebaseAuth.instance.currentUser?.getIdToken()),
       _uid = uid ?? (() => FirebaseAuth.instance.currentUser?.uid),
       _storageInjected = storage;

  FirebaseStorage get _storage => _storageInjected ??= FirebaseStorage.instance;

  Future<Map<String, String>> _headersAutenticados() async {
    final token = await _token();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Sessão expirada. Entre novamente na sua conta.',
        statusCode: 401,
      );
    }
    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
  }

  Future<dynamic> _requisicao(
    String metodo,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final headers = await _headersAutenticados();
    final uri = Uri.parse('${EditalRepository.baseUrl}$path');
    late http.Response resposta;

    try {
      if (metodo == 'GET') {
        resposta = await _client.get(uri, headers: headers).timeout(_timeout);
      } else {
        resposta = await _client
            .post(
              uri,
              headers: headers,
              body: jsonEncode(body ?? const <String, dynamic>{}),
            )
            .timeout(_timeout);
      }
    } on TimeoutException {
      if (kDebugMode) debugPrint('[SuporteRepository] Timeout em $metodo $uri');
      throw const ApiException(
        'Tempo esgotado ao conectar ao suporte. Verifique sua internet e tente novamente.',
      );
    } on http.ClientException catch (e) {
      if (kDebugMode) {
        debugPrint('[SuporteRepository] Erro de rede em $metodo $uri: $e');
      }
      throw const ApiException(
        'Sem conexão com o servidor do suporte. Verifique sua internet.',
      );
    }

    if (resposta.statusCode == 401) {
      throw const ApiException(
        'Sessão expirada. Entre novamente na sua conta.',
        statusCode: 401,
      );
    }

    if (resposta.statusCode == 429) {
      final msgApi = _extrairMensagemErro(resposta.bodyBytes);
      throw ApiException(
        msgApi ??
            'Muitas solicitações ao suporte em pouco tempo. Aguarde alguns minutos e tente novamente.',
        statusCode: 429,
      );
    }

    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      final msgApi = _extrairMensagemErro(resposta.bodyBytes);
      if (kDebugMode) {
        debugPrint(
          '[SuporteRepository] HTTP ${resposta.statusCode} em $metodo $uri',
        );
      }
      throw ApiException(
        msgApi ?? 'Erro no suporte (HTTP ${resposta.statusCode}).',
        statusCode: resposta.statusCode,
      );
    }

    if (resposta.bodyBytes.isEmpty) return <String, dynamic>{};

    try {
      return jsonDecode(utf8.decode(resposta.bodyBytes));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SuporteRepository] JSON inválido em $metodo $uri: $e');
      }
      throw const ApiException('Resposta inválida do servidor de suporte.');
    }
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
    } catch (_) {}
    return null;
  }

  Future<List<SuporteAnexoModel>> uploadImagensSuporte({
    required List<AnexoPreparado> imagens,
    void Function(double progresso)? aoProgredir,
  }) async {
    if (imagens.isEmpty) return const [];
    if (imagens.length > maxImagensPorEnvio) {
      throw const FormatException(
        'Você pode enviar no máximo $maxImagensPorEnvio imagens por mensagem.',
      );
    }

    final uid = _uid();
    if (uid == null || uid.isEmpty) {
      throw const ApiException(
        'Sessão expirada. Entre novamente na sua conta.',
        statusCode: 401,
      );
    }

    for (final imagem in imagens) {
      if (imagem.tipo != 'imagem') {
        throw const FormatException(
          'Apenas imagens (JPG, PNG ou WEBP) podem ser anexadas no suporte.',
        );
      }
      AnexoMaterialHelper.validarTamanhoArquivo(imagem.tamanhoBytes);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final totalBytes = imagens.fold<int>(
      0,
      (soma, item) => soma + item.tamanhoBytes,
    );
    var bytesConcluidos = 0;

    final refsEnviados = <Reference>[];
    final anexos = <SuporteAnexoModel>[];

    try {
      for (var i = 0; i < imagens.length; i++) {
        final imagem = imagens[i];
        final nomeSanitizado = AnexoMaterialHelper.sanitizarNomeArquivo(
          imagem.nomeArquivo,
        );
        final storagePath =
            'usuarios/$uid/suporte/${timestamp}_${i}_$nomeSanitizado';
        final ref = _storage.ref(storagePath);

        final task = ref.putData(
          imagem.bytes,
          SettableMetadata(contentType: imagem.mimeType),
        );

        StreamSubscription<TaskSnapshot>? sub;
        if (aoProgredir != null) {
          sub = task.snapshotEvents.listen((snapshot) {
            if (totalBytes > 0) {
              final enviado = bytesConcluidos + snapshot.bytesTransferred;
              aoProgredir((enviado / totalBytes).clamp(0.0, 1.0));
            }
          });
        }

        try {
          await task;
        } finally {
          await sub?.cancel();
        }

        refsEnviados.add(ref);
        bytesConcluidos += imagem.tamanhoBytes;
        final downloadUrl = await ref.getDownloadURL();
        anexos.add(
          SuporteAnexoModel(
            url: downloadUrl,
            storagePath: storagePath,
            nomeArquivo: imagem.nomeArquivo,
            mimeType: imagem.mimeType,
            tamanhoBytes: imagem.tamanhoBytes,
          ),
        );
      }
      return anexos;
    } catch (_) {
      await _removerAnexosStorage(refsEnviados);
      rethrow;
    }
  }

  Future<void> _removerAnexosStorage(Iterable<Reference> refs) async {
    for (final ref in refs) {
      try {
        await ref.delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SuporteRepository] Falha no rollback do Storage: $e');
        }
      }
    }
  }

  Future<void> _removerPathsStorage(Iterable<String> paths) async {
    for (final path in paths) {
      if (path.isEmpty) continue;
      try {
        await _storage.ref(path).delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SuporteRepository] Falha ao remover $path: $e');
        }
      }
    }
  }

  Future<List<SuporteChamadoModel>> listarChamados() async {
    final dados = await _requisicao('GET', '/usuarios/suporte/chamados');
    List<dynamic> lista = const [];
    if (dados is List) {
      lista = dados;
    } else if (dados is Map) {
      for (final chave in const ['chamados', 'data', 'items']) {
        if (dados[chave] is List) {
          lista = dados[chave] as List;
          break;
        }
      }
    }

    return lista
        .whereType<Map>()
        .map(
          (item) =>
              SuporteChamadoModel.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<SuporteChamadoModel> criarChamado({
    required String categoria,
    required String assunto,
    required String mensagem,
    List<AnexoPreparado> imagens = const [],
    void Function(double progresso)? aoProgredir,
  }) async {
    final anexos = await uploadImagensSuporte(
      imagens: imagens,
      aoProgredir: aoProgredir,
    );

    try {
      final dados = await _requisicao(
        'POST',
        '/usuarios/suporte/chamados',
        body: {
          'categoria': categoria,
          'assunto': assunto.trim(),
          'mensagem': mensagem.trim(),
          if (anexos.isNotEmpty)
            'anexos': anexos.map((a) => a.toJson()).toList(),
        },
      );
      if (dados is Map) {
        return SuporteChamadoModel.fromJson(Map<String, dynamic>.from(dados));
      }
      throw const ApiException('Resposta inválida ao criar chamado.');
    } catch (_) {
      if (anexos.isNotEmpty) {
        await _removerPathsStorage(anexos.map((a) => a.storagePath));
      }
      rethrow;
    }
  }

  Future<SuporteChamadoModel> buscarChamado(String chamadoId) async {
    final idLimpo = chamadoId.trim();
    if (idLimpo.isEmpty) {
      throw const ApiException('Identificador de chamado inválido.');
    }
    final dados = await _requisicao(
      'GET',
      '/usuarios/suporte/chamados/${Uri.encodeComponent(idLimpo)}',
    );
    if (dados is Map) {
      return SuporteChamadoModel.fromJson(Map<String, dynamic>.from(dados));
    }
    throw const ApiException('Resposta inválida ao carregar chamado.');
  }

  Future<SuporteMensagemModel> enviarMensagem({
    required String chamadoId,
    required String mensagem,
    List<AnexoPreparado> imagens = const [],
    void Function(double progresso)? aoProgredir,
  }) async {
    final idLimpo = chamadoId.trim();
    if (idLimpo.isEmpty) {
      throw const ApiException('Identificador de chamado inválido.');
    }

    final anexos = await uploadImagensSuporte(
      imagens: imagens,
      aoProgredir: aoProgredir,
    );

    try {
      final dados = await _requisicao(
        'POST',
        '/usuarios/suporte/chamados/${Uri.encodeComponent(idLimpo)}/mensagens',
        body: {
          'mensagem': mensagem.trim(),
          if (anexos.isNotEmpty)
            'anexos': anexos.map((a) => a.toJson()).toList(),
        },
      );
      if (dados is Map) {
        final mapa = Map<String, dynamic>.from(dados);
        final msgBruta = mapa['mensagem'] is Map
            ? Map<String, dynamic>.from(mapa['mensagem'] as Map)
            : mapa;
        return SuporteMensagemModel.fromJson(msgBruta);
      }
      return SuporteMensagemModel(
        id: '',
        autor: 'usuario',
        autorNome: '',
        texto: mensagem.trim(),
        criadoEm: DateTime.now(),
        anexos: anexos,
      );
    } catch (_) {
      if (anexos.isNotEmpty) {
        await _removerPathsStorage(anexos.map((a) => a.storagePath));
      }
      rethrow;
    }
  }
}
