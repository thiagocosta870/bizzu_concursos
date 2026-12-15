import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:bizzu_concursos/models/material_estudo_model.dart';

/// Configuração isolada de cota de anexos por usuário.
///
/// Pronta para ser sobrescrita futuramente conforme o plano do usuário
/// (ex.: Free vs Pro via assinatura/claims no Firestore ou Auth).
class CotaAnexosPlano {
  final int maxAnexos;
  final int maxBytesTotais;

  const CotaAnexosPlano({
    required this.maxAnexos,
    required this.maxBytesTotais,
  });

  /// Cota inicial padrão (plano Free).
  static const CotaAnexosPlano free = CotaAnexosPlano(
    maxAnexos: 5,
    maxBytesTotais: 20 * 1024 * 1024, // 20 MB
  );

  /// Cota ativa padrão até a ativação de planos pagos.
  static const CotaAnexosPlano padrao = free;
}

class AnexoInfoValidado {
  final String extensao;
  final String tipo;
  final String mimeType;

  const AnexoInfoValidado({
    required this.extensao,
    required this.tipo,
    required this.mimeType,
  });

  bool get isImagem => tipo == 'imagem';
}

class AnexoPreparado {
  final Uint8List bytes;
  final String nomeArquivo;
  final String extensao;
  final String tipo;
  final String mimeType;
  final bool foiComprimido;

  const AnexoPreparado({
    required this.bytes,
    required this.nomeArquivo,
    required this.extensao,
    required this.tipo,
    required this.mimeType,
    this.foiComprimido = false,
  });

  int get tamanhoBytes => bytes.length;
}

class AnexoMaterialHelper {
  static const int maxTamanhoArquivoBytes = 5 * 1024 * 1024; // 5 MB
  static const int maxDimensaoImagemPx = 1600;
  static const int qualidadeImagemJpeg = 75;

  static const List<String> extensoesImagem = ['jpg', 'jpeg', 'png', 'webp'];

  static const List<String> extensoesPermitidas = [
    'pdf',
    'jpg',
    'jpeg',
    'png',
    'webp',
    'zip',
  ];

  static String extrairExtensao(String nomeArquivo) {
    final limpo = nomeArquivo.trim().split(RegExp(r'[/\\]')).last;
    final ponto = limpo.lastIndexOf('.');
    if (ponto <= 0 || ponto == limpo.length - 1) return '';
    return limpo.substring(ponto + 1).toLowerCase();
  }

  static AnexoInfoValidado validarExtensao(String nomeArquivo) {
    final extensao = extrairExtensao(nomeArquivo);
    switch (extensao) {
      case 'pdf':
        return const AnexoInfoValidado(
          extensao: 'pdf',
          tipo: 'pdf',
          mimeType: 'application/pdf',
        );
      case 'jpg':
      case 'jpeg':
        return AnexoInfoValidado(
          extensao: extensao,
          tipo: 'imagem',
          mimeType: 'image/jpeg',
        );
      case 'png':
        return const AnexoInfoValidado(
          extensao: 'png',
          tipo: 'imagem',
          mimeType: 'image/png',
        );
      case 'webp':
        return const AnexoInfoValidado(
          extensao: 'webp',
          tipo: 'imagem',
          mimeType: 'image/webp',
        );
      case 'zip':
        return const AnexoInfoValidado(
          extensao: 'zip',
          tipo: 'zip',
          mimeType: 'application/zip',
        );
      default:
        throw const FormatException(
          'Formato não suportado. Selecione apenas PDF, imagem (JPG, PNG, WEBP) ou ZIP.',
        );
    }
  }

  static void validarTamanhoArquivo(int tamanhoBytes) {
    if (tamanhoBytes <= 0) {
      throw const FormatException('O arquivo selecionado está vazio.');
    }
    if (tamanhoBytes > maxTamanhoArquivoBytes) {
      throw FormatException(
        'O arquivo tem ${formatarTamanho(tamanhoBytes)} e excede o limite de '
        '${formatarTamanho(maxTamanhoArquivoBytes)}. Reduza o tamanho ou '
        'compacte o arquivo antes de enviar.',
      );
    }
  }

  static ({int quantidadeAnexos, int bytesUsados}) calcularUsoCota(
    Iterable<MaterialEstudoModel> materiais,
  ) {
    var quantidade = 0;
    var bytes = 0;
    for (final material in materiais) {
      if (!material.isAnexo) continue;
      final itens = material.todosAnexos;
      quantidade += itens.isNotEmpty ? itens.length : 1;
      bytes += material.tamanhoTotalBytes;
    }
    return (quantidadeAnexos: quantidade, bytesUsados: bytes);
  }

  static void validarCotaUsuario({
    required Iterable<MaterialEstudoModel> materiaisExistentes,
    required int novoTamanhoBytes,
    int quantidadeNovosAnexos = 1,
    CotaAnexosPlano cota = CotaAnexosPlano.padrao,
  }) {
    final uso = calcularUsoCota(materiaisExistentes);
    if (uso.quantidadeAnexos + quantidadeNovosAnexos > cota.maxAnexos) {
      final disponiveis = (cota.maxAnexos - uso.quantidadeAnexos).clamp(
        0,
        cota.maxAnexos,
      );
      throw FormatException(
        disponiveis == 0
            ? 'Você atingiu o limite de ${cota.maxAnexos} anexos salvos. '
                  'Exclua um anexo antigo para enviar outro.'
            : 'Você selecionou $quantidadeNovosAnexos arquivos, mas restam apenas '
                  '$disponiveis vaga(s) no limite de ${cota.maxAnexos} anexos.',
      );
    }
    if (uso.bytesUsados + novoTamanhoBytes > cota.maxBytesTotais) {
      throw FormatException(
        'Este envio ultrapassa o limite total de '
        '${formatarTamanho(cota.maxBytesTotais)} em anexos '
        '(uso atual: ${formatarTamanho(uso.bytesUsados)}). '
        'Exclua anexos antigos ou compacte os arquivos.',
      );
    }
  }

  static String tituloPadraoDoArquivo(String nomeArquivo) {
    final base = nomeArquivo.trim().split(RegExp(r'[/\\]')).last;
    final ponto = base.lastIndexOf('.');
    final semExtensao = ponto > 0 ? base.substring(0, ponto) : base;
    final limpo = semExtensao.trim();
    return limpo.isEmpty ? 'Anexo' : limpo;
  }

  static String sanitizarNomeArquivo(String nomeArquivo) {
    final base = nomeArquivo.trim().split(RegExp(r'[/\\]')).last;
    const acentos = <String, String>{
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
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
      'Á': 'A',
      'À': 'A',
      'Â': 'A',
      'Ã': 'A',
      'Ä': 'A',
      'É': 'E',
      'È': 'E',
      'Ê': 'E',
      'Ë': 'E',
      'Í': 'I',
      'Ì': 'I',
      'Î': 'I',
      'Ï': 'I',
      'Ó': 'O',
      'Ò': 'O',
      'Ô': 'O',
      'Õ': 'O',
      'Ö': 'O',
      'Ú': 'U',
      'Ù': 'U',
      'Û': 'U',
      'Ü': 'U',
      'Ç': 'C',
      'Ñ': 'N',
    };
    final semAcentos = base.replaceAllMapped(
      RegExp(r'[áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ]'),
      (m) => acentos[m.group(0)]!,
    );
    final seguro = semAcentos
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^\.+'), '');
    if (seguro.isEmpty) return 'arquivo';
    if (seguro.length <= 100) return seguro;
    final ext = extrairExtensao(seguro);
    if (ext.isNotEmpty && ext.length < 10) {
      final limiteBase = 100 - ext.length - 1;
      return '${seguro.substring(0, limiteBase)}.$ext';
    }
    return seguro.substring(0, 100);
  }

  static String caminhoStorage(
    String uid,
    String materialId,
    String nomeArquivo,
  ) => 'usuarios/$uid/materiais/${materialId}_${sanitizarNomeArquivo(nomeArquivo)}';

  static String extensaoParaCacheAnexo(
    MaterialAnexoItem anexo, {
    String tipoFallback = 'imagem',
  }) {
    final doNome = extrairExtensao(anexo.nomeArquivo);
    if (extensoesPermitidas.contains(doNome)) return doNome;

    final doPath = extrairExtensao(anexo.storagePath);
    if (extensoesPermitidas.contains(doPath)) return doPath;

    switch (anexo.mimeType) {
      case 'application/pdf':
        return 'pdf';
      case 'image/jpeg':
        return 'jpg';
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      case 'application/zip':
        return 'zip';
      default:
        return switch (tipoFallback) {
          'pdf' => 'pdf',
          'imagem' => 'jpg',
          'zip' => 'zip',
          _ => 'bin',
        };
    }
  }

  static String extensaoParaCache(MaterialEstudoModel material) {
    final doNome = material.nomeArquivo != null
        ? extrairExtensao(material.nomeArquivo!)
        : '';
    if (extensoesPermitidas.contains(doNome)) return doNome;

    final doPath = material.storagePath != null
        ? extrairExtensao(material.storagePath!)
        : '';
    if (extensoesPermitidas.contains(doPath)) return doPath;

    switch (material.mimeType) {
      case 'application/pdf':
        return 'pdf';
      case 'image/jpeg':
        return 'jpg';
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      case 'application/zip':
        return 'zip';
      default:
        return switch (material.tipo) {
          'pdf' => 'pdf',
          'imagem' => 'jpg',
          'zip' => 'zip',
          _ => 'bin',
        };
    }
  }

  static String formatarTamanho(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    final mb = bytes / (1024 * 1024);
    final arredondado = double.parse(mb.toStringAsFixed(1));
    final formatado = arredondado == arredondado.truncateToDouble()
        ? arredondado.toInt().toString()
        : arredondado.toStringAsFixed(1).replaceAll('.', ',');
    return '$formatado MB';
  }

  /// Redimensiona (máx. 1600px) e comprime imagens (~75% JPEG ou PNG otimizado)
  /// antes de validar o limite de 5 MB. Função pura, própria para rodar em isolate.
  static AnexoPreparado prepararAnexoParaUpload({
    required Uint8List bytes,
    required String nomeArquivo,
  }) {
    final info = validarExtensao(nomeArquivo);
    if (bytes.isEmpty) {
      throw const FormatException('O arquivo selecionado está vazio.');
    }

    var bytesFinais = bytes;
    var extensaoFinal = info.extensao;
    var mimeFinal = info.mimeType;
    var nomeFinal = nomeArquivo.trim().split(RegExp(r'[/\\]')).last;
    var comprimido = false;

    if (info.isImagem) {
      final resultado = _comprimirImagem(bytes, info);
      bytesFinais = resultado.bytes;
      extensaoFinal = resultado.extensao;
      mimeFinal = resultado.mimeType;
      comprimido = resultado.comprimido;
      if (extensaoFinal != info.extensao) {
        nomeFinal = '${tituloPadraoDoArquivo(nomeFinal)}.$extensaoFinal';
      }
    }

    validarTamanhoArquivo(bytesFinais.length);

    return AnexoPreparado(
      bytes: bytesFinais,
      nomeArquivo: nomeFinal,
      extensao: extensaoFinal,
      tipo: info.tipo,
      mimeType: mimeFinal,
      foiComprimido: comprimido,
    );
  }

  static ({
    Uint8List bytes,
    String extensao,
    String mimeType,
    bool comprimido,
  })
  _comprimirImagem(Uint8List bytesOriginais, AnexoInfoValidado info) {
    try {
      final decodificada = img.decodeImage(bytesOriginais);
      if (decodificada == null) {
        return (
          bytes: bytesOriginais,
          extensao: info.extensao,
          mimeType: info.mimeType,
          comprimido: false,
        );
      }

      final precisaRedimensionar =
          decodificada.width > maxDimensaoImagemPx ||
          decodificada.height > maxDimensaoImagemPx;

      final processada = precisaRedimensionar
          ? (decodificada.width >= decodificada.height
                ? img.copyResize(decodificada, width: maxDimensaoImagemPx)
                : img.copyResize(decodificada, height: maxDimensaoImagemPx))
          : decodificada;

      Uint8List codificada;
      String extensaoSaida;
      String mimeSaida;

      if (info.extensao == 'png' && processada.hasAlpha) {
        codificada = Uint8List.fromList(img.encodePng(processada, level: 6));
        extensaoSaida = 'png';
        mimeSaida = 'image/png';
      } else if (info.extensao == 'webp' &&
          !precisaRedimensionar &&
          bytesOriginais.length <= maxTamanhoArquivoBytes) {
        return (
          bytes: bytesOriginais,
          extensao: info.extensao,
          mimeType: info.mimeType,
          comprimido: false,
        );
      } else {
        codificada = Uint8List.fromList(
          img.encodeJpg(processada, quality: qualidadeImagemJpeg),
        );
        extensaoSaida = 'jpg';
        mimeSaida = 'image/jpeg';
      }

      if (!precisaRedimensionar && codificada.length >= bytesOriginais.length) {
        return (
          bytes: bytesOriginais,
          extensao: info.extensao,
          mimeType: info.mimeType,
          comprimido: false,
        );
      }

      return (
        bytes: codificada,
        extensao: extensaoSaida,
        mimeType: mimeSaida,
        comprimido: true,
      );
    } catch (_) {
      return (
        bytes: bytesOriginais,
        extensao: info.extensao,
        mimeType: info.mimeType,
        comprimido: false,
      );
    }
  }
}
