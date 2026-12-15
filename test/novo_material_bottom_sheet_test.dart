import 'dart:typed_data';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/views/widgets/novo_material_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MaterialControllerFalso extends MaterialEstudoController {
  final List<ConcursoModel> concursos;
  final List<String> assuntos;
  Map<String, String?>? materialSalvo;
  Map<String, dynamic>? anexoSalvo;
  List<Map<String, dynamic>>? anexosSalvos;

  _MaterialControllerFalso({required this.concursos, this.assuntos = const []});

  @override
  Future<List<ConcursoModel>> buscarConcursosUsuario() async => concursos;

  @override
  Future<List<String>> buscarAssuntosDaMateria(
    String concursoId,
    String materia,
  ) async => assuntos;

  @override
  Future<void> salvarMaterial({
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required String url,
    required String tipo,
  }) async {
    materialSalvo = {
      'concursoId': concursoId,
      'materia': materia,
      'assunto': assunto,
      'titulo': titulo,
      'url': url,
      'tipo': tipo,
    };
  }

  @override
  Future<MaterialEstudoModel> salvarAnexo({
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required AnexoPreparado anexo,
    void Function(double progresso)? aoProgredir,
  }) async {
    aoProgredir?.call(0.5);
    aoProgredir?.call(1.0);
    final tituloFinal = titulo.trim().isNotEmpty
        ? titulo.trim()
        : AnexoMaterialHelper.tituloPadraoDoArquivo(anexo.nomeArquivo);
    anexoSalvo = {
      'concursoId': concursoId,
      'materia': materia,
      'assunto': assunto,
      'titulo': tituloFinal,
      'nomeArquivo': anexo.nomeArquivo,
      'tipo': anexo.tipo,
      'mimeType': anexo.mimeType,
      'tamanhoBytes': anexo.tamanhoBytes,
    };
    return MaterialEstudoModel(
      id: 'anexo-1',
      materia: materia,
      assunto: assunto,
      concursoId: concursoId,
      titulo: tituloFinal,
      tipo: anexo.tipo,
      origem: MaterialEstudoModel.origemAnexo,
      storagePath: 'usuarios/u1/materiais/anexo-1_${anexo.nomeArquivo}',
      nomeArquivo: anexo.nomeArquivo,
      tamanhoBytes: anexo.tamanhoBytes,
      mimeType: anexo.mimeType,
      criadoEm: 1,
    );
  }

  @override
  Future<AnexoPreparado> prepararAnexo({
    required Uint8List bytes,
    required String nomeArquivo,
  }) async => AnexoMaterialHelper.prepararAnexoParaUpload(
    bytes: bytes,
    nomeArquivo: nomeArquivo,
  );

  @override
  Future<MaterialEstudoModel> salvarAnexos({
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required List<AnexoPreparado> anexos,
    void Function(double progresso)? aoProgredir,
  }) async {
    aoProgredir?.call(1.0);
    anexosSalvos = anexos
        .map(
          (a) => {
            'nomeArquivo': a.nomeArquivo,
            'tipo': a.tipo,
            'tamanhoBytes': a.tamanhoBytes,
          },
        )
        .toList();
    return MaterialEstudoModel(
      id: 'anexo-multi',
      materia: materia,
      assunto: assunto,
      concursoId: concursoId,
      titulo: titulo.trim().isNotEmpty
          ? titulo.trim()
          : AnexoMaterialHelper.tituloPadraoDoArquivo(anexos.first.nomeArquivo),
      tipo: anexos.first.tipo,
      origem: MaterialEstudoModel.origemAnexo,
      criadoEm: 1,
    );
  }
}

Future<void> _abrirModal(
  WidgetTester tester,
  _MaterialControllerFalso controller, {
  SelecionadorArquivoAnexo? selecionarArquivo,
  SelecionadorArquivosAnexo? selecionarArquivos,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (context) => NovoMaterialBottomSheet(
                controller: controller,
                selecionarArquivo: selecionarArquivo,
                selecionarArquivos: selecionarArquivos,
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sem concurso mostra orientação e impede salvar', (tester) async {
    await _abrirModal(tester, _MaterialControllerFalso(concursos: []));

    expect(
      find.textContaining('Cadastre um concurso primeiro'),
      findsOneWidget,
    );
    final salvar = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Salvar link'),
    );
    expect(salvar.onPressed, isNull);
  });

  testWidgets('um concurso pré-selecionado salva matéria e assunto exatos', (
    tester,
  ) async {
    const assuntoLongo =
        'Controle de constitucionalidade concentrado e difuso em casos de '
        'competência dos tribunais superiores';
    final controller = _MaterialControllerFalso(
      concursos: [
        ConcursoModel(
          id: 'concurso-1',
          nome: 'Órgão',
          cargo: 'Cargo',
          dataProva: '',
          materias: 'Direito Constitucional|Português',
        ),
      ],
      assuntos: [assuntoLongo],
    );
    await _abrirModal(tester, controller);

    final concurso = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const ValueKey('concurso-material')),
    );
    expect(concurso.initialValue, 'concurso-1');

    await tester.tap(find.byKey(const ValueKey('materia-concurso-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Direito Constitucional').last);
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('assunto-concurso-1-Direito Constitucional')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(assuntoLongo).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Link (URL)'),
      'https://exemplo.com/aula',
    );
    final salvar = find.widgetWithText(ElevatedButton, 'Salvar link');
    await tester.ensureVisible(salvar);
    await tester.tap(salvar);
    await tester.pumpAndSettle();

    expect(controller.materialSalvo, {
      'concursoId': 'concurso-1',
      'materia': 'Direito Constitucional',
      'assunto': assuntoLongo,
      'titulo': '',
      'url': 'https://exemplo.com/aula',
      'tipo': 'video',
    });
  });

  testWidgets('trocar concurso limpa matéria e assunto anteriores', (
    tester,
  ) async {
    final controller = _MaterialControllerFalso(
      concursos: [
        ConcursoModel(
          id: 'concurso-a',
          nome: 'Órgão A',
          cargo: '',
          dataProva: '',
          materias: 'Matemática',
        ),
        ConcursoModel(
          id: 'concurso-b',
          nome: 'Órgão B',
          cargo: '',
          dataProva: '',
          materias: 'Português',
        ),
      ],
      assuntos: ['Equações'],
    );
    await _abrirModal(tester, controller);

    await tester.tap(find.byKey(const ValueKey('concurso-material')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Órgão A').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('materia-concurso-a')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Matemática').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('assunto-concurso-a-Matemática')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equações').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('concurso-material')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Órgão B').last);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const ValueKey('materia-concurso-b')),
          )
          .initialValue,
      isNull,
    );
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const ValueKey('assunto-concurso-b-null')),
          )
          .initialValue,
      '',
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Salvar link'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('modo anexo escolhe PDF e usa nome sem extensão como título padrão', (
    tester,
  ) async {
    final controller = _MaterialControllerFalso(
      concursos: [
        ConcursoModel(
          id: 'concurso-1',
          nome: 'Órgão',
          cargo: 'Cargo',
          dataProva: '',
          materias: 'Direito Constitucional',
        ),
      ],
      assuntos: ['Direitos Fundamentais'],
    );
    await _abrirModal(
      tester,
      controller,
      selecionarArquivo: () async => (
        nome: 'Resumo Art 5.pdf',
        bytes: Uint8List.fromList(List.filled(2048, 7)),
      ),
    );

    await tester.tap(find.text('Anexo (PDF, Imagem ou ZIP)'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Link (URL)'), findsNothing);
    expect(find.byKey(const ValueKey('escolher-anexo-material')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('materia-concurso-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Direito Constitucional').last);
    await tester.pumpAndSettle();

    final botaoEscolher = find.byKey(const ValueKey('escolher-anexo-material'));
    await tester.ensureVisible(botaoEscolher);
    await tester.tap(botaoEscolher);
    await tester.pumpAndSettle();

    expect(find.text('Resumo Art 5.pdf'), findsOneWidget);
    expect(find.text('2 KB'), findsOneWidget);

    final salvar = find.widgetWithText(ElevatedButton, 'Salvar anexo');
    await tester.ensureVisible(salvar);
    await tester.tap(salvar);
    await tester.pumpAndSettle();

    expect(controller.anexoSalvo, {
      'concursoId': 'concurso-1',
      'materia': 'Direito Constitucional',
      'assunto': '',
      'titulo': 'Resumo Art 5',
      'nomeArquivo': 'Resumo Art 5.pdf',
      'tipo': 'pdf',
      'mimeType': 'application/pdf',
      'tamanhoBytes': 2048,
    });
  });

  testWidgets('modo anexo permite selecionar múltiplas imagens e salvar galeria', (
    tester,
  ) async {
    final controller = _MaterialControllerFalso(
      concursos: [
        ConcursoModel(
          id: 'concurso-1',
          nome: 'Órgão',
          cargo: 'Cargo',
          dataProva: '',
          materias: 'Português',
        ),
      ],
    );

    await _abrirModal(
      tester,
      controller,
      selecionarArquivos: ({required bool somenteImagens}) async {
        if (somenteImagens) {
          return [
            (nome: 'pag3.jpg', bytes: Uint8List.fromList([1, 2, 3, 4])),
          ];
        }
        return [
          (nome: 'pag1.jpg', bytes: Uint8List.fromList([1, 2, 3, 4])),
          (nome: 'pag2.jpg', bytes: Uint8List.fromList([5, 6, 7, 8])),
        ];
      },
    );

    await tester.tap(find.text('Anexo (PDF, Imagem ou ZIP)'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('materia-concurso-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Português').last);
    await tester.pumpAndSettle();

    final botaoEscolher = find.byKey(const ValueKey('escolher-anexo-material'));
    await tester.ensureVisible(botaoEscolher);
    await tester.tap(botaoEscolher);
    await tester.pumpAndSettle();

    expect(find.textContaining('2 imagens'), findsOneWidget);

    final botaoMais = find.byKey(
      const ValueKey('adicionar-mais-imagens-material'),
    );
    await tester.ensureVisible(botaoMais);
    await tester.tap(botaoMais);
    await tester.pumpAndSettle();

    expect(find.textContaining('3 imagens'), findsOneWidget);

    final salvar = find.widgetWithText(ElevatedButton, 'Salvar anexo');
    await tester.ensureVisible(salvar);
    await tester.tap(salvar);
    await tester.pumpAndSettle();

    expect(controller.anexosSalvos?.length, 3);
  });
}
