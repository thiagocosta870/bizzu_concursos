import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/repositories/edital_repository.dart';
import 'package:bizzu_concursos/models/repositories/suporte_repository.dart';
import 'package:bizzu_concursos/models/suporte_chamado_model.dart';

AnexoPreparado _prepararImagemSuporteEmIsolate(
  ({Uint8List bytes, String nomeArquivo}) entrada,
) => AnexoMaterialHelper.prepararAnexoParaUpload(
  bytes: entrada.bytes,
  nomeArquivo: entrada.nomeArquivo,
);

class SuporteController {
  static const int maxCaracteresMensagem = 10000;

  final SuporteRepository _repository;

  SuporteController({SuporteRepository? repository})
    : _repository = repository ?? SuporteRepository();

  Future<List<SuporteChamadoModel>> listarChamados() =>
      _repository.listarChamados();

  Future<SuporteChamadoModel> buscarChamado(String chamadoId) =>
      _repository.buscarChamado(chamadoId);

  Future<AnexoPreparado> prepararImagem({
    required Uint8List bytes,
    required String nomeArquivo,
  }) async {
    final info = AnexoMaterialHelper.validarExtensao(nomeArquivo);
    if (!info.isImagem) {
      throw const FormatException(
        'Apenas imagens (JPG, PNG ou WEBP) podem ser anexadas no suporte.',
      );
    }
    if (bytes.isEmpty) {
      throw const FormatException('A imagem selecionada está vazia.');
    }
    return compute(_prepararImagemSuporteEmIsolate, (
      bytes: bytes,
      nomeArquivo: nomeArquivo,
    ));
  }

  Future<SuporteChamadoModel> abrirChamado({
    required String categoria,
    required String assunto,
    required String mensagem,
    List<AnexoPreparado> imagens = const [],
    void Function(double progresso)? aoProgredir,
  }) async {
    if (assunto.trim().isEmpty) {
      throw const FormatException('Informe o assunto do chamado.');
    }
    _validarMensagem(mensagem, imagens);
    if (imagens.length > SuporteRepository.maxImagensPorEnvio) {
      throw const FormatException(
        'Você pode anexar no máximo ${SuporteRepository.maxImagensPorEnvio} imagens por chamado.',
      );
    }
    return _repository.criarChamado(
      categoria: categoria,
      assunto: assunto,
      mensagem: mensagem,
      imagens: imagens,
      aoProgredir: aoProgredir,
    );
  }

  Future<SuporteMensagemModel> enviarMensagem({
    required String chamadoId,
    required String mensagem,
    List<AnexoPreparado> imagens = const [],
    void Function(double progresso)? aoProgredir,
  }) async {
    _validarMensagem(mensagem, imagens);
    if (imagens.length > SuporteRepository.maxImagensPorEnvio) {
      throw const FormatException(
        'Você pode anexar no máximo ${SuporteRepository.maxImagensPorEnvio} imagens por mensagem.',
      );
    }
    return _repository.enviarMensagem(
      chamadoId: chamadoId,
      mensagem: mensagem,
      imagens: imagens,
      aoProgredir: aoProgredir,
    );
  }

  static void _validarMensagem(String mensagem, List<AnexoPreparado> imagens) {
    final tamanho = mensagem.trim().length;
    if (tamanho < 2 && imagens.isEmpty) {
      throw const FormatException(
        'A mensagem deve ter pelo menos 2 caracteres ou uma imagem anexada.',
      );
    }
    if (tamanho > maxCaracteresMensagem) {
      throw const FormatException(
        'A mensagem deve ter no máximo $maxCaracteresMensagem caracteres.',
      );
    }
  }

  static String descreverErro(Object erro) {
    if (erro is ApiException) return erro.mensagem;
    if (erro is FormatException) return erro.message;
    if (erro is StateError) return erro.message;
    if (erro is FirebaseException) {
      switch (erro.code) {
        case 'unauthorized':
        case 'permission-denied':
          return 'Sem permissão para enviar imagens ao suporte. Tente entrar novamente.';
        case 'unauthenticated':
          return 'Sessão expirada. Entre novamente na sua conta.';
        case 'retry-limit-exceeded':
        case 'unavailable':
          return 'Falha de conexão ao enviar imagens. Verifique sua internet.';
      }
    }
    return 'Não foi possível concluir a solicitação. Tente novamente.';
  }
}
