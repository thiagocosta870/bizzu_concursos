class MaterialAnexoItem {
  final String storagePath;
  final String nomeArquivo;
  final int tamanhoBytes;
  final String mimeType;

  const MaterialAnexoItem({
    required this.storagePath,
    required this.nomeArquivo,
    required this.tamanhoBytes,
    required this.mimeType,
  });

  factory MaterialAnexoItem.fromMap(Map<String, dynamic> map) {
    String texto(String chave) => map[chave]?.toString().trim() ?? '';
    final tam = map['tamanhoBytes'];
    final tamanho = tam is num
        ? tam.toInt()
        : int.tryParse(tam?.toString() ?? '') ?? 0;
    return MaterialAnexoItem(
      storagePath: texto('storagePath'),
      nomeArquivo: texto('nomeArquivo'),
      tamanhoBytes: tamanho >= 0 ? tamanho : 0,
      mimeType: texto('mimeType'),
    );
  }

  Map<String, dynamic> toMap() => {
    'storagePath': storagePath,
    'nomeArquivo': nomeArquivo,
    'tamanhoBytes': tamanhoBytes,
    'mimeType': mimeType,
  };
}

class MaterialEstudoModel {
  static const String origemLink = 'link';
  static const String origemAnexo = 'anexo';

  static const Set<String> tiposSuportados = {
    'video',
    'pdf',
    'imagem',
    'zip',
    'site',
    'outro',
  };

  final String id;
  final String materia;
  final String assunto;
  final String? concursoId;
  final String titulo;
  final String url;
  final String tipo;
  final String origem;
  final String? storagePath;
  final String? nomeArquivo;
  final int? tamanhoBytes;
  final String? mimeType;
  final List<MaterialAnexoItem> anexos;
  final int criadoEm;

  const MaterialEstudoModel({
    required this.id,
    required this.materia,
    required this.assunto,
    this.concursoId,
    required this.titulo,
    this.url = '',
    required this.tipo,
    this.origem = origemLink,
    this.storagePath,
    this.nomeArquivo,
    this.tamanhoBytes,
    this.mimeType,
    this.anexos = const [],
    required this.criadoEm,
  });

  bool get isAnexo => origem == origemAnexo;
  bool get isLink => !isAnexo;

  /// Lista normalizada de anexos, retrocompatível com documentos antigos
  /// que possuem apenas `storagePath`/`nomeArquivo`/`tamanhoBytes`/`mimeType`.
  List<MaterialAnexoItem> get todosAnexos {
    if (anexos.isNotEmpty) return anexos;
    if (isAnexo && storagePath != null && storagePath!.isNotEmpty) {
      return [
        MaterialAnexoItem(
          storagePath: storagePath!,
          nomeArquivo: nomeArquivo ?? '',
          tamanhoBytes: tamanhoBytes ?? 0,
          mimeType: mimeType ?? '',
        ),
      ];
    }
    return const [];
  }

  int get quantidadeAnexos => todosAnexos.length;

  int get tamanhoTotalBytes {
    if (anexos.isNotEmpty) {
      return anexos.fold<int>(0, (soma, item) => soma + item.tamanhoBytes);
    }
    return tamanhoBytes ?? 0;
  }

  factory MaterialEstudoModel.fromMap(Map<String, dynamic> map, String id) {
    String texto(String chave) => map[chave]?.toString().trim() ?? '';
    String? textoOpcional(String chave) {
      final valor = texto(chave);
      return valor.isEmpty ? null : valor;
    }

    final tipo = texto('tipo');
    final origemBruta = texto('origem');
    final criadoEm = map['criadoEm'];
    final tamanhoBruto = map['tamanhoBytes'];
    final tamanho = tamanhoBruto is num
        ? tamanhoBruto.toInt()
        : int.tryParse(tamanhoBruto?.toString() ?? '');

    final anexosLista = <MaterialAnexoItem>[];
    final anexosRaw = map['anexos'];
    if (anexosRaw is List) {
      for (final item in anexosRaw) {
        if (item is Map) {
          final parsed = MaterialAnexoItem.fromMap(
            Map<String, dynamic>.from(item),
          );
          if (parsed.storagePath.isNotEmpty) {
            anexosLista.add(parsed);
          }
        }
      }
    }

    final storagePathTopo =
        textoOpcional('storagePath') ??
        (anexosLista.isNotEmpty ? anexosLista.first.storagePath : null);
    final nomeTopo =
        textoOpcional('nomeArquivo') ??
        (anexosLista.isNotEmpty && anexosLista.first.nomeArquivo.isNotEmpty
            ? anexosLista.first.nomeArquivo
            : null);
    final mimeTopo =
        textoOpcional('mimeType') ??
        (anexosLista.isNotEmpty && anexosLista.first.mimeType.isNotEmpty
            ? anexosLista.first.mimeType
            : null);
    final tamanhoTopo = tamanho != null && tamanho >= 0
        ? tamanho
        : (anexosLista.isNotEmpty
              ? anexosLista.fold<int>(0, (s, a) => s + a.tamanhoBytes)
              : null);

    return MaterialEstudoModel(
      id: id,
      materia: texto('materia'),
      assunto: texto('assunto'),
      concursoId: textoOpcional('concursoId'),
      titulo: texto('titulo'),
      url: texto('url'),
      tipo: tiposSuportados.contains(tipo) ? tipo : 'outro',
      origem: origemBruta == origemAnexo ? origemAnexo : origemLink,
      storagePath: storagePathTopo,
      nomeArquivo: nomeTopo,
      tamanhoBytes: tamanhoTopo,
      mimeType: mimeTopo,
      anexos: anexosLista,
      criadoEm: criadoEm is num
          ? criadoEm.toInt()
          : int.tryParse(criadoEm?.toString() ?? '') ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'materia': materia,
    'assunto': assunto,
    if (concursoId != null && concursoId!.isNotEmpty) 'concursoId': concursoId,
    'titulo': titulo,
    'url': url,
    'tipo': tipo,
    'origem': origem,
    if (storagePath != null && storagePath!.isNotEmpty)
      'storagePath': storagePath,
    if (nomeArquivo != null && nomeArquivo!.isNotEmpty)
      'nomeArquivo': nomeArquivo,
    if (tamanhoBytes != null) 'tamanhoBytes': tamanhoBytes,
    if (mimeType != null && mimeType!.isNotEmpty) 'mimeType': mimeType,
    if (anexos.isNotEmpty)
      'anexos': anexos.map((item) => item.toMap()).toList(),
    'criadoEm': criadoEm,
  };
}
