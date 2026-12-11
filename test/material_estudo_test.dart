import 'package:flutter_test/flutter_test.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';

void main() {
  test(
    'matérias do concurso preservam nomes e removem vazios e duplicatas',
    () {
      final concurso = ConcursoModel(
        id: 'concurso-1',
        nome: 'Concurso',
        cargo: 'Cargo',
        dataProva: '',
        materias:
            ' Direito Constitucional | | direito constitucional | Português ',
      );
      expect(MaterialEstudoController.extrairMateriasDoConcurso(concurso), [
        'Direito Constitucional',
        'Português',
      ]);
      concurso.materias = 'Matemática, , Matemática, Informática';
      expect(MaterialEstudoController.extrairMateriasDoConcurso(concurso), [
        'Matemática',
        'Informática',
      ]);
    },
  );

  group('URL de material', () {
    test('adiciona HTTPS a um link colado sem protocolo', () {
      expect(
        MaterialEstudoController.normalizarUrl('  www.youtube.com/aula  '),
        'https://www.youtube.com/aula',
      );
      expect(
        MaterialEstudoController.normalizarUrl('http://exemplo.com/aula'),
        'http://exemplo.com/aula',
      );
    });

    test('recusa esquemas inseguros e hosts inválidos', () {
      for (final url in [
        'javascript:alert(1)',
        'ftp://exemplo.com/aula',
        'https://exemplo..com',
        'https://usuario@exemplo.com',
        'https://exemplo.com/aula com espaço',
      ]) {
        expect(
          () => MaterialEstudoController.normalizarUrl(url),
          throwsFormatException,
          reason: url,
        );
      }
    });
  });

  test('modelo tolera campos ausentes e tipo desconhecido', () {
    final material = MaterialEstudoModel.fromMap({
      'materia': 42,
      'tipo': 'desconhecido',
      'criadoEm': '123',
    }, 'doc-1');
    expect(material.id, 'doc-1');
    expect(material.materia, '42');
    expect(material.assunto, '');
    expect(material.tipo, 'outro');
    expect(material.criadoEm, 123);
  });

  test('atalho encontra links ignorando caixa e espaços extras', () {
    final materiais = [
      MaterialEstudoModel.fromMap({
        'materia': '  Língua   Portuguesa ',
        'assunto': '  Crase ',
        'titulo': 'Aula de crase',
        'url': 'https://exemplo.com/aula',
        'tipo': 'video',
        'criadoEm': 1,
      }, 'link-1'),
    ];
    final encontrados = MaterialEstudoController.materiaisDoAssunto(
      materiais,
      'língua portuguesa',
      'CRASE',
    );
    expect(encontrados.map((item) => item.id), ['link-1']);
  });

  test('busca ignora acentos no título, matéria e assunto', () {
    final materiais = [
      MaterialEstudoModel.fromMap({
        'materia': 'Informática',
        'assunto': 'Ética e legislação',
        'titulo': 'Introdução à computação',
        'tipo': 'pdf',
      }, 'link-2'),
    ];
    for (final busca in ['informatica', 'etica', 'introducao']) {
      final encontrados = MaterialEstudoController.filtrarMateriais(
        materiais,
        busca: busca,
        tipo: 'todos',
      );
      expect(encontrados.map((item) => item.id), ['link-2'], reason: busca);
    }
    expect(
      MaterialEstudoController.filtrarMateriais(
        materiais,
        busca: 'etica',
        tipo: 'video',
      ),
      isEmpty,
    );
  });
}
