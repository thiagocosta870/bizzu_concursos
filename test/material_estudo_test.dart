import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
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

  group('MaterialEstudoModel retrocompatibilidade e anexos', () {
    test('documento legado sem origem assume link e campos de anexo nulos', () {
      final legado = MaterialEstudoModel.fromMap({
        'materia': 'Direito Penal',
        'assunto': 'Tipicidade',
        'titulo': 'Aula 01',
        'url': 'https://exemplo.com/penal',
        'tipo': 'video',
        'criadoEm': 1700000000000,
      }, 'doc-legado');

      expect(legado.origem, 'link');
      expect(legado.isLink, isTrue);
      expect(legado.isAnexo, isFalse);
      expect(legado.storagePath, isNull);
      expect(legado.nomeArquivo, isNull);
      expect(legado.tamanhoBytes, isNull);
      expect(legado.mimeType, isNull);

      final mapa = legado.toMap();
      expect(mapa['origem'], 'link');
      expect(mapa.containsKey('storagePath'), isFalse);
      expect(mapa.containsKey('nomeArquivo'), isFalse);
      expect(mapa.containsKey('tamanhoBytes'), isFalse);
      expect(mapa.containsKey('mimeType'), isFalse);
    });

    test('serializa e desserializa anexo com imagem, pdf e zip', () {
      for (final caso in [
        ('pdf', 'application/pdf', 'resumo.pdf'),
        ('imagem', 'image/jpeg', 'mapa_mental.jpg'),
        ('zip', 'application/zip', 'questoes.zip'),
      ]) {
        final original = MaterialEstudoModel(
          id: 'mat-${caso.$1}',
          materia: 'Português',
          assunto: 'Sintaxe',
          concursoId: 'conc-1',
          titulo: 'Material ${caso.$1}',
          tipo: caso.$1,
          origem: MaterialEstudoModel.origemAnexo,
          storagePath: 'usuarios/u1/materiais/mat-${caso.$1}_${caso.$3}',
          nomeArquivo: caso.$3,
          tamanhoBytes: 430080,
          mimeType: caso.$2,
          criadoEm: 1700000001000,
        );

        final mapa = original.toMap();
        final restaurado = MaterialEstudoModel.fromMap(mapa, original.id);

        expect(restaurado.isAnexo, isTrue);
        expect(restaurado.origem, 'anexo');
        expect(restaurado.tipo, caso.$1);
        expect(restaurado.storagePath, original.storagePath);
        expect(restaurado.nomeArquivo, caso.$3);
        expect(restaurado.tamanhoBytes, 430080);
        expect(restaurado.mimeType, caso.$2);
        expect(restaurado.url, '');
        expect(restaurado.todosAnexos.length, 1);
        expect(restaurado.tamanhoTotalBytes, 430080);
      }
    });

    test('serializa e contabiliza múltiplos anexos de imagem mantendo retrocompatibilidade', () {
      final galeria = MaterialEstudoModel(
        id: 'mat-galeria',
        materia: 'Direito Administrativo',
        assunto: 'Atos Administrativos',
        titulo: 'Quadro da aula',
        tipo: 'imagem',
        origem: MaterialEstudoModel.origemAnexo,
        storagePath: 'usuarios/u1/materiais/mat-galeria_0_p1.jpg',
        nomeArquivo: 'p1.jpg',
        tamanhoBytes: 780000,
        mimeType: 'image/jpeg',
        anexos: const [
          MaterialAnexoItem(
            storagePath: 'usuarios/u1/materiais/mat-galeria_0_p1.jpg',
            nomeArquivo: 'p1.jpg',
            tamanhoBytes: 250000,
            mimeType: 'image/jpeg',
          ),
          MaterialAnexoItem(
            storagePath: 'usuarios/u1/materiais/mat-galeria_1_p2.jpg',
            nomeArquivo: 'p2.jpg',
            tamanhoBytes: 260000,
            mimeType: 'image/jpeg',
          ),
          MaterialAnexoItem(
            storagePath: 'usuarios/u1/materiais/mat-galeria_2_p3.jpg',
            nomeArquivo: 'p3.jpg',
            tamanhoBytes: 270000,
            mimeType: 'image/jpeg',
          ),
        ],
        criadoEm: 1700000002000,
      );

      final restaurado = MaterialEstudoModel.fromMap(
        galeria.toMap(),
        galeria.id,
      );
      expect(restaurado.quantidadeAnexos, 3);
      expect(restaurado.tamanhoTotalBytes, 780000);
      expect(restaurado.storagePath, 'usuarios/u1/materiais/mat-galeria_0_p1.jpg');

      final uso = AnexoMaterialHelper.calcularUsoCota([restaurado]);
      expect(uso.quantidadeAnexos, 3);
      expect(uso.bytesUsados, 780000);

      // Com 3 imagens já salvas (limite padrão = 5), tentar enviar +3 deve falhar.
      expect(
        () => AnexoMaterialHelper.validarCotaUsuario(
          materiaisExistentes: [restaurado],
          quantidadeNovosAnexos: 3,
          novoTamanhoBytes: 300000,
        ),
        throwsFormatException,
      );
      // Enviar +2 (total = 5) deve ser permitido.
      expect(
        () => AnexoMaterialHelper.validarCotaUsuario(
          materiaisExistentes: [restaurado],
          quantidadeNovosAnexos: 2,
          novoTamanhoBytes: 200000,
        ),
        returnsNormally,
      );
    });
  });

  group('Validação de anexos (extensão, tamanho, compressão e cota)', () {
    test('valida extensões permitidas e define MIME e tipo exatos', () {
      final esperados = {
        'edital.PDF': ('pdf', 'application/pdf'),
        'esquema.jpg': ('imagem', 'image/jpeg'),
        'foto.JPEG': ('imagem', 'image/jpeg'),
        'mapa.png': ('imagem', 'image/png'),
        'resumo.webp': ('imagem', 'image/webp'),
        'pacote.zip': ('zip', 'application/zip'),
      };
      for (final entry in esperados.entries) {
        final info = AnexoMaterialHelper.validarExtensao(entry.key);
        expect(info.tipo, entry.value.$1, reason: entry.key);
        expect(info.mimeType, entry.value.$2, reason: entry.key);
      }

      for (final invalido in ['virus.exe', 'doc.docx', 'sem_extensao', '']) {
        expect(
          () => AnexoMaterialHelper.validarExtensao(invalido),
          throwsFormatException,
          reason: invalido,
        );
      }
    });

    test('valida limite máximo de 5 MB por arquivo', () {
      expect(
        () => AnexoMaterialHelper.validarTamanhoArquivo(0),
        throwsFormatException,
      );
      expect(
        () => AnexoMaterialHelper.validarTamanhoArquivo(
          AnexoMaterialHelper.maxTamanhoArquivoBytes,
        ),
        returnsNormally,
      );
      expect(
        () => AnexoMaterialHelper.validarTamanhoArquivo(
          AnexoMaterialHelper.maxTamanhoArquivoBytes + 1,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'mensagem',
            contains('5 MB'),
          ),
        ),
      );
    });

    test('redimensiona imagem grande antes de validar upload', () {
      final grande = img.Image(width: 2400, height: 1200);
      img.fill(grande, color: img.ColorRgb8(20, 40, 80));
      final bytesOriginais = Uint8List.fromList(img.encodePng(grande));

      final preparado = AnexoMaterialHelper.prepararAnexoParaUpload(
        bytes: bytesOriginais,
        nomeArquivo: 'Resumo Quadro.png',
      );

      final decodificada = img.decodeImage(preparado.bytes)!;
      expect(decodificada.width, lessThanOrEqualTo(1600));
      expect(decodificada.height, lessThanOrEqualTo(1600));
      expect(preparado.tipo, 'imagem');
      expect(preparado.mimeType, 'image/jpeg');
      expect(preparado.foiComprimido, isTrue);
    });

    test('controla cota de quantidade e espaço total por usuário', () {
      MaterialEstudoModel anexo(String id, int bytes) => MaterialEstudoModel(
        id: id,
        materia: 'Direito',
        assunto: 'Geral',
        titulo: id,
        tipo: 'pdf',
        origem: MaterialEstudoModel.origemAnexo,
        storagePath: 'usuarios/u1/materiais/${id}_doc.pdf',
        nomeArquivo: 'doc.pdf',
        tamanhoBytes: bytes,
        mimeType: 'application/pdf',
        criadoEm: 1,
      );

      final link = MaterialEstudoModel(
        id: 'link-1',
        materia: 'Direito',
        assunto: 'Geral',
        titulo: 'Link',
        url: 'https://exemplo.com',
        tipo: 'site',
        criadoEm: 1,
      );

      // Links não entram na cota de anexos.
      final cincoAnexos = [
        link,
        for (var i = 0; i < 5; i++) anexo('a$i', 1024 * 1024),
      ];
      expect(
        () => AnexoMaterialHelper.validarCotaUsuario(
          materiaisExistentes: cincoAnexos,
          novoTamanhoBytes: 1024,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'mensagem',
            contains('limite de 5 anexos'),
          ),
        ),
      );

      // Ultrapassa 20 MB totais mesmo com menos de 5 anexos.
      final quatroGrandes = [
        for (var i = 0; i < 4; i++) anexo('g$i', 5 * 1024 * 1024),
      ];
      expect(
        () => AnexoMaterialHelper.validarCotaUsuario(
          materiaisExistentes: quatroGrandes,
          novoTamanhoBytes: 1024,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'mensagem',
            contains('20 MB'),
          ),
        ),
      );

      // Sobrescrita de cota (ex.: futuro plano Pro) permite envio.
      const cotaPro = CotaAnexosPlano(
        maxAnexos: 50,
        maxBytesTotais: 200 * 1024 * 1024,
      );
      expect(
        () => AnexoMaterialHelper.validarCotaUsuario(
          materiaisExistentes: cincoAnexos,
          novoTamanhoBytes: 2 * 1024 * 1024,
          cota: cotaPro,
        ),
        returnsNormally,
      );
    });

    test('formata tamanho, título padrão e caminho sanitizado no Storage', () {
      expect(AnexoMaterialHelper.formatarTamanho(512), '512 B');
      expect(AnexoMaterialHelper.formatarTamanho(420 * 1024), '420 KB');
      expect(
        AnexoMaterialHelper.formatarTamanho((1.8 * 1024 * 1024).round()),
        '1,8 MB',
      );
      expect(
        AnexoMaterialHelper.tituloPadraoDoArquivo('Resumo Crase.pdf'),
        'Resumo Crase',
      );
      expect(
        AnexoMaterialHelper.caminhoStorage(
          'uid1',
          'mat9',
          'Resumo Ação Penal (2026).pdf',
        ),
        'usuarios/uid1/materiais/mat9_Resumo_Acao_Penal_2026_.pdf',
      );
    });
  });
}
