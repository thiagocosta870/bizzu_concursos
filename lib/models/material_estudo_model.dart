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
    required this.criadoEm,
  });

  bool get isAnexo => origem == origemAnexo;
  bool get isLink => !isAnexo;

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

    return MaterialEstudoModel(
      id: id,
      materia: texto('materia'),
      assunto: texto('assunto'),
      concursoId: textoOpcional('concursoId'),
      titulo: texto('titulo'),
      url: texto('url'),
      tipo: tiposSuportados.contains(tipo) ? tipo : 'outro',
      origem: origemBruta == origemAnexo ? origemAnexo : origemLink,
      storagePath: textoOpcional('storagePath'),
      nomeArquivo: textoOpcional('nomeArquivo'),
      tamanhoBytes: tamanho != null && tamanho >= 0 ? tamanho : null,
      mimeType: textoOpcional('mimeType'),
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
    'criadoEm': criadoEm,
  };
}
