import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/models/repositories/assunto_repository.dart';
import 'package:bizzu_concursos/models/repositories/concurso_repository.dart';
import 'package:bizzu_concursos/models/repositories/material_estudo_repository.dart';

AnexoPreparado _prepararAnexoEmIsolate(
  ({Uint8List bytes, String nomeArquivo}) entrada,
) => AnexoMaterialHelper.prepararAnexoParaUpload(
  bytes: entrada.bytes,
  nomeArquivo: entrada.nomeArquivo,
);

class MaterialEstudoController {
  late final MaterialEstudoRepository _repository = MaterialEstudoRepository();
  late final ConcursoRepository _concursoRepository = ConcursoRepository();
  late final AssuntoRepository _assuntoRepository = AssuntoRepository();

  /// Cota padrão de anexos por usuário.
  /// Pode ser sobrescrita no construtor quando houver planos Free/Pro.
  final CotaAnexosPlano cotaAnexos;

  MaterialEstudoController({this.cotaAnexos = CotaAnexosPlano.padrao});

  String get _uid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw StateError('Entre na sua conta para acessar materiais.');
    }
    return uid;
  }

  Stream<List<MaterialEstudoModel>> streamMateriais() =>
      _repository.streamMateriais(_uid);

  Future<List<ConcursoModel>> buscarConcursosUsuario() =>
      _concursoRepository.buscarConcursos(_uid, relancarErro: true);

  Future<List<String>> buscarAssuntosDaMateria(
    String concursoId,
    String materia,
  ) async {
    final assuntos = await _assuntoRepository.buscarAssuntosDaMateria(
      _uid,
      concursoId,
      materia,
    );
    return _nomesUnicos(assuntos);
  }

  static List<String> extrairMateriasDoConcurso(ConcursoModel concurso) {
    final raw = concurso.materias;
    final separador = raw.contains('|') ? '|' : ',';
    return _nomesUnicos(raw.split(separador));
  }

  static List<String> _nomesUnicos(Iterable<String> nomes) {
    final vistos = <String>{};
    return nomes.map((nome) => nome.trim()).where((nome) {
      return nome.isNotEmpty && vistos.add(normalizarBusca(nome));
    }).toList();
  }

  static String normalizarUrl(String valor) {
    var texto = valor.trim();
    if (texto.isEmpty) throw const FormatException('Informe um link.');
    if (!texto.contains('://') &&
        !RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(texto)) {
      texto = 'https://$texto';
    }
    final uri = Uri.tryParse(texto);
    final host = uri?.host ?? '';
    final partesHost = host.split('.');
    final rotuloValido = RegExp(r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?$');
    final hostValido =
        partesHost.length >= 2 &&
        partesHost.every(
          (parte) => parte.length <= 63 && rotuloValido.hasMatch(parte),
        );
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.hasAuthority ||
        !hostValido ||
        uri.userInfo.isNotEmpty ||
        texto.contains(RegExp(r'\s'))) {
      throw const FormatException('Informe uma URL válida (http ou https).');
    }
    return uri.toString();
  }

  Future<void> salvarMaterial({
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required String url,
    required String tipo,
  }) async {
    final urlNormalizada = normalizarUrl(url);
    if (!MaterialEstudoModel.tiposSuportados.contains(tipo)) {
      throw const FormatException('Selecione um tipo de material válido.');
    }
    final tituloFinal = titulo.trim().isNotEmpty
        ? titulo.trim()
        : assunto.trim().isNotEmpty
        ? assunto.trim()
        : Uri.parse(urlNormalizada).host;
    final material = MaterialEstudoModel(
      id: '',
      materia: materia.trim(),
      assunto: assunto.trim(),
      concursoId: concursoId?.trim(),
      titulo: tituloFinal,
      url: urlNormalizada,
      tipo: tipo,
      origem: MaterialEstudoModel.origemLink,
      criadoEm: DateTime.now().millisecondsSinceEpoch,
    );
    await _repository.salvarMaterial(_uid, material);
  }

  Future<AnexoPreparado> prepararAnexo({
    required Uint8List bytes,
    required String nomeArquivo,
  }) async {
    final info = AnexoMaterialHelper.validarExtensao(nomeArquivo);
    if (bytes.isEmpty) {
      throw const FormatException('O arquivo selecionado está vazio.');
    }
    if (!info.isImagem) {
      return AnexoMaterialHelper.prepararAnexoParaUpload(
        bytes: bytes,
        nomeArquivo: nomeArquivo,
      );
    }
    return compute(_prepararAnexoEmIsolate, (
      bytes: bytes,
      nomeArquivo: nomeArquivo,
    ));
  }

  Future<MaterialEstudoModel> salvarAnexo({
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required AnexoPreparado anexo,
    void Function(double progresso)? aoProgredir,
  }) => salvarAnexos(
    materia: materia,
    assunto: assunto,
    concursoId: concursoId,
    titulo: titulo,
    anexos: [anexo],
    aoProgredir: aoProgredir,
  );

  Future<MaterialEstudoModel> salvarAnexos({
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
    if (anexos.length > 1 && anexos.any((item) => item.tipo != 'imagem')) {
      throw const FormatException(
        'Apenas imagens podem ser agrupadas no mesmo material. Para PDF ou ZIP, envie 1 arquivo por material.',
      );
    }

    var totalBytes = 0;
    for (final anexo in anexos) {
      AnexoMaterialHelper.validarExtensao(anexo.nomeArquivo);
      AnexoMaterialHelper.validarTamanhoArquivo(anexo.tamanhoBytes);
      totalBytes += anexo.tamanhoBytes;
    }

    final existentes = await _repository.buscarMateriais(_uid);
    AnexoMaterialHelper.validarCotaUsuario(
      materiaisExistentes: existentes,
      quantidadeNovosAnexos: anexos.length,
      novoTamanhoBytes: totalBytes,
      cota: cotaAnexos,
    );

    final tituloFinal = titulo.trim().isNotEmpty
        ? titulo.trim()
        : AnexoMaterialHelper.tituloPadraoDoArquivo(anexos.first.nomeArquivo);

    return _repository.salvarAnexos(
      uid: _uid,
      materia: materia.trim(),
      assunto: assunto.trim(),
      concursoId: concursoId?.trim(),
      titulo: tituloFinal,
      anexos: anexos,
      aoProgredir: aoProgredir,
    );
  }

  Future<void> excluirMaterial(MaterialEstudoModel material) =>
      _repository.excluirMaterial(_uid, material);

  Future<void> abrirLink(String url) async {
    final uri = Uri.parse(normalizarUrl(url));
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Não foi possível abrir o link.');
      }
    } catch (_) {
      throw StateError(
        'Não foi possível abrir o link. Verifique seu navegador.',
      );
    }
  }

  Future<File> obterArquivoAnexo(MaterialEstudoModel material) async {
    final arquivos = await obterArquivosAnexo(material);
    return arquivos.first;
  }

  Future<List<File>> obterArquivosAnexo(MaterialEstudoModel material) async {
    try {
      return await _repository.obterArquivosLocais(material);
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') {
        throw StateError(
          'Este arquivo não foi encontrado na nuvem. Ele pode ter sido removido.',
        );
      }
      if (e.code == 'unauthorized' || e.code == 'unauthenticated') {
        throw StateError(
          'Sem permissão para baixar o anexo. Entre novamente na sua conta.',
        );
      }
      throw StateError(
        'Não foi possível baixar o anexo. Verifique sua conexão e tente novamente.',
      );
    }
  }

  Future<void> abrirArquivoNativo(File arquivo, {String? mimeType}) async {
    final resultado = await OpenFilex.open(arquivo.path, type: mimeType);
    switch (resultado.type) {
      case ResultType.done:
        return;
      case ResultType.noAppToOpen:
        throw StateError(
          'Nenhum aplicativo instalado no celular consegue abrir este tipo de arquivo.',
        );
      case ResultType.permissionDenied:
        throw StateError('Sem permissão para abrir o arquivo no aparelho.');
      case ResultType.fileNotFound:
        throw StateError(
          'Arquivo não encontrado no cache local. Tente abrir novamente.',
        );
      case ResultType.error:
        throw StateError(
          'Não foi possível abrir o arquivo. Verifique se há um leitor instalado.',
        );
    }
  }

  static String descreverErro(Object erro) {
    if (erro is FormatException) return erro.message;
    if (erro is StateError) return erro.message;
    if (erro is FirebaseException) {
      switch (erro.code) {
        case 'unauthorized':
        case 'permission-denied':
          return 'Sem permissão para enviar anexos. Verifique seu login ou as regras do Storage.';
        case 'unauthenticated':
          return 'Sessão expirada. Entre novamente na sua conta.';
        case 'quota-exceeded':
          return 'Limite de armazenamento atingido no momento. Tente novamente mais tarde.';
        case 'canceled':
          return 'Envio cancelado.';
        case 'retry-limit-exceeded':
        case 'unavailable':
          return 'Falha de conexão ao enviar o anexo. Verifique sua internet e tente novamente.';
      }
    }
    return 'Não foi possível concluir a operação. Tente novamente.';
  }

  static String normalizarBusca(String valor) {
    const acentos = <String, String>{
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'å': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
      'ý': 'y',
      'ÿ': 'y',
    };
    final texto = valor.trim().toLowerCase().replaceAllMapped(
      RegExp(r'[áàâãäåéèêëíìîïóòôõöúùûüçñýÿ]'),
      (match) => acentos[match.group(0)]!,
    );
    return texto
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static List<MaterialEstudoModel> filtrarMateriais(
    List<MaterialEstudoModel> materiais, {
    required String busca,
    required String tipo,
  }) {
    final termo = normalizarBusca(busca);
    return materiais.where((material) {
      if (tipo != 'todos' && material.tipo != tipo) return false;
      final texto = normalizarBusca(
        '${material.titulo} ${material.materia} ${material.assunto} ${material.nomeArquivo ?? ''}',
      );
      return texto.contains(termo);
    }).toList();
  }

  static List<MaterialEstudoModel> materiaisDoAssunto(
    List<MaterialEstudoModel> materiais,
    String materia,
    String assunto,
  ) {
    final materiaNormalizada = normalizarBusca(materia);
    final assuntoNormalizado = normalizarBusca(assunto);
    return materiais
        .where(
          (material) =>
              normalizarBusca(material.materia) == materiaNormalizada &&
              normalizarBusca(material.assunto) == assuntoNormalizado,
        )
        .toList();
  }
}
