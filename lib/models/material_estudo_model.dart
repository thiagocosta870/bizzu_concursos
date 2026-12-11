class MaterialEstudoModel {
  final String id;
  final String materia;
  final String assunto;
  final String? concursoId;
  final String titulo;
  final String url;
  final String tipo;
  final int criadoEm;

  const MaterialEstudoModel({
    required this.id,
    required this.materia,
    required this.assunto,
    this.concursoId,
    required this.titulo,
    required this.url,
    required this.tipo,
    required this.criadoEm,
  });

  factory MaterialEstudoModel.fromMap(Map<String, dynamic> map, String id) {
    String texto(String chave) => map[chave]?.toString().trim() ?? '';
    final tipo = texto('tipo');
    final criadoEm = map['criadoEm'];
    return MaterialEstudoModel(
      id: id,
      materia: texto('materia'),
      assunto: texto('assunto'),
      concursoId: texto('concursoId').isEmpty ? null : texto('concursoId'),
      titulo: texto('titulo'),
      url: texto('url'),
      tipo: const {'video', 'pdf', 'site', 'outro'}.contains(tipo)
          ? tipo
          : 'outro',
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
    'criadoEm': criadoEm,
  };
}
