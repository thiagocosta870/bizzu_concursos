import 'dart:typed_data';
import 'package:bizzu_concursos/controllers/cadastro_concurso_controller.dart';
import 'package:bizzu_concursos/models/repositories/edital_ia_repository.dart';

class CadastroConcursoIaController {
  final EditalIaRepository repository;
  CadastroConcursoController? _cadastro;
  CadastroConcursoController get cadastro =>
      _cadastro ??= CadastroConcursoController();
  CadastroConcursoIaController({EditalIaRepository? repository, this._cadastro})
    : repository = repository ?? EditalIaRepository();

  String? pdfBase64;
  String? fileName;
  String? cargoAlvo;
  Map<String, dynamic>? cargos;
  Map<String, dynamic>? detalhes;

  Future<void> selecionarPdf(Uint8List bytes, String nome) async {
    final codificado = EditalIaRepository.codificarPdf(bytes);
    if (!nome.toLowerCase().endsWith('.pdf')) {
      throw const FormatException('Selecione um arquivo PDF.');
    }
    final resultado = await repository.buscarCargos(codificado, nome);
    pdfBase64 = codificado;
    fileName = nome;
    cargoAlvo = null;
    detalhes = null;
    cargos = resultado;
  }

  Future<void> extrair(String cargo) async {
    if (pdfBase64 == null || fileName == null) {
      throw StateError('Selecione um PDF.');
    }
    cargoAlvo = cargo;
    detalhes = await repository.extrairCargo(pdfBase64!, fileName!, cargo);
  }

  Future<void> salvar({
    required String usuarioId,
    required String orgao,
    required String cargo,
    required String dataProva,
    required Map<String, List<String>> materias,
  }) async {
    if (orgao.trim().isEmpty ||
        cargo.trim().isEmpty ||
        dataProva.trim().isEmpty ||
        materias.isEmpty) {
      throw const FormatException(
        'Preencha órgão, cargo, data e ao menos uma matéria.',
      );
    }
    await cadastro.salvarConcursoImportado(
      nome: orgao.trim(),
      cargo: cargo.trim(),
      dataProva: dataProva.trim(),
      materiasSelecionadas: materias.keys.toList(),
      materiasDaApi: materias.entries
          .map((e) => {'nome': e.key, 'assuntos': e.value})
          .toList(),
      usuarioId: usuarioId,
    );
  }
}
