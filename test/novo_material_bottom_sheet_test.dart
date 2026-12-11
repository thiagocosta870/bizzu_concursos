import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/views/widgets/novo_material_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MaterialControllerFalso extends MaterialEstudoController {
  final List<ConcursoModel> concursos;
  final List<String> assuntos;
  Map<String, String?>? materialSalvo;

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
}

Future<void> _abrirModal(
  WidgetTester tester,
  _MaterialControllerFalso controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (context) =>
                  NovoMaterialBottomSheet(controller: controller),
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
}
