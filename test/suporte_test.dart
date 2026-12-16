import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:bizzu_concursos/controllers/suporte_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/repositories/edital_repository.dart';
import 'package:bizzu_concursos/models/repositories/suporte_repository.dart';
import 'package:bizzu_concursos/models/suporte_chamado_model.dart';

void main() {
  group('SuporteChamadoModel / Mensagem / Anexos', () {
    test('faz parsing defensivo de chamado com mensagens e múltiplos anexos', () {
      final chamado = SuporteChamadoModel.fromJson({
        'chamado': {
          'id': 'ch-1',
          'categoria': 'bug',
          'assunto': 'Erro ao importar PDF',
          'status': 'respondido',
          'naoLidoUsuario': true,
          'criadoEm': '2026-12-10T12:00:00.000Z',
        },
        'mensagens': [
          {
            'id': 'm-1',
            'autor': 'usuario',
            'texto': 'Segue os prints do erro.',
            'criadoEm': 1765368000000,
            'anexos': [
              {
                'url': 'https://cdn.exemplo/print1.jpg',
                'storagePath': 'usuarios/u1/suporte/1_0_print1.jpg',
                'nomeArquivo': 'print1.jpg',
                'mimeType': 'image/jpeg',
                'tamanhoBytes': 120000,
              },
              {
                'url': 'https://cdn.exemplo/print2.png',
                'storagePath': 'usuarios/u1/suporte/1_1_print2.png',
                'nomeArquivo': 'print2.png',
                'mimeType': 'image/png',
                'tamanhoBytes': 85000,
              },
            ],
          },
          {
            'id': 'm-2',
            'autor': 'suporte',
            'autorNome': 'Equipe Bizzu',
            'mensagem': 'Já corrigimos, tente novamente!',
            'criadoEm': {'_seconds': 1765371600},
          },
        ],
      });

      expect(chamado.id, 'ch-1');
      expect(chamado.categoriaLabel, 'Erro / Bug');
      expect(chamado.statusLabel, 'Respondido');
      expect(chamado.naoLidoUsuario, isTrue);
      expect(chamado.totalAnexos, 2);
      expect(chamado.ultimaMensagem, 'Já corrigimos, tente novamente!');
      expect(chamado.mensagens.length, 2);
      expect(chamado.mensagens.first.isSuporte, isFalse);
      expect(chamado.mensagens.first.anexos.length, 2);
      expect(chamado.mensagens.last.isSuporte, isTrue);

      final roundTrip = SuporteChamadoModel.fromJson(chamado.toJson());
      expect(roundTrip.id, 'ch-1');
      expect(roundTrip.mensagens.first.anexos.length, 2);
    });

    test('tolera categoria e status desconhecidos', () {
      final chamado = SuporteChamadoModel.fromJson({
        'id': 'ch-2',
        'categoria': 'inexistente',
        'status': 'qualquer',
        'assunto': 'Teste',
      });
      expect(chamado.categoria, 'duvida');
      expect(chamado.categoriaLabel, 'Dúvida');
      expect(chamado.status, 'aberto');
      expect(chamado.statusLabel, 'Aberto');
    });
  });

  group('SuporteRepository HTTP', () {
    test('envia Bearer Token e consome rotas de chamados e mensagens', () async {
      final rotas = <String>[];
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token-suporte');
        rotas.add('${request.method} ${request.url.path}');

        if (request.method == 'GET' &&
            request.url.path == '/usuarios/suporte/chamados') {
          return http.Response(
            jsonEncode({
              'chamados': [
                {
                  'id': 'c1',
                  'categoria': 'duvida',
                  'assunto': 'Dúvida cronômetro',
                  'status': 'aberto',
                  'totalAnexos': 1,
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.method == 'POST' &&
            request.url.path == '/usuarios/suporte/chamados') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['categoria'], 'edital');
          expect(body['assunto'], 'Novo edital');
          expect(body['mensagem'], 'Por favor adicionar edital X');
          expect(body.keys, containsAll(['categoria', 'assunto', 'mensagem']));
          return http.Response(
            jsonEncode({
              'id': 'c2',
              'categoria': 'edital',
              'assunto': 'Novo edital',
              'status': 'aberto',
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.method == 'GET' &&
            request.url.path == '/usuarios/suporte/chamados/c2') {
          return http.Response(
            jsonEncode({
              'id': 'c2',
              'categoria': 'edital',
              'assunto': 'Novo edital',
              'status': 'aberto',
              'mensagens': [
                {'id': 'm1', 'autor': 'usuario', 'texto': 'Olá'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.method == 'POST' &&
            request.url.path == '/usuarios/suporte/chamados/c2/mensagens') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, {'mensagem': 'Réplica'});
          return http.Response(
            jsonEncode({
              'mensagem': {'id': 'm2', 'autor': 'usuario', 'texto': 'Réplica'},
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        return http.Response('Not found', 404);
      });

      final repo = SuporteRepository(
        client: client,
        token: () async => 'token-suporte',
        uid: () => 'uid-1',
      );

      final lista = await repo.listarChamados();
      expect(lista.length, 1);
      expect(lista.first.totalAnexos, 1);

      final criado = await repo.criarChamado(
        categoria: 'edital',
        assunto: 'Novo edital',
        mensagem: 'Por favor adicionar edital X',
      );
      expect(criado.id, 'c2');

      final detalhe = await repo.buscarChamado('c2');
      expect(detalhe.mensagens.length, 1);

      final replica = await repo.enviarMensagem(
        chamadoId: 'c2',
        mensagem: 'Réplica',
      );
      expect(replica.texto, 'Réplica');

      expect(rotas, [
        'GET /usuarios/suporte/chamados',
        'POST /usuarios/suporte/chamados',
        'GET /usuarios/suporte/chamados/c2',
        'POST /usuarios/suporte/chamados/c2/mensagens',
      ]);
    });

    test(
      'envia até 10000 caracteres no campo mensagem das duas rotas',
      () async {
        final textoLongo = 'a' * 10000;
        final corpos = <Map<String, dynamic>>[];
        final repo = SuporteRepository(
          client: MockClient((request) async {
            corpos.add(jsonDecode(request.body) as Map<String, dynamic>);
            if (request.url.path.endsWith('/mensagens')) {
              return http.Response(
                jsonEncode({
                  'id': 'm1',
                  'autor': 'usuario',
                  'texto': textoLongo,
                }),
                201,
              );
            }
            return http.Response(
              jsonEncode({
                'id': 'c1',
                'categoria': 'duvida',
                'assunto': 'Teste',
              }),
              201,
            );
          }),
          token: () async => 'token',
          uid: () => 'uid-1',
        );
        final controller = SuporteController(repository: repo);

        await controller.abrirChamado(
          categoria: 'duvida',
          assunto: 'Teste',
          mensagem: textoLongo,
        );
        await controller.enviarMensagem(chamadoId: 'c1', mensagem: textoLongo);

        expect(corpos, hasLength(2));
        expect(corpos[0], {
          'categoria': 'duvida',
          'assunto': 'Teste',
          'mensagem': textoLongo,
        });
        expect(corpos[1], {'mensagem': textoLongo});
      },
    );

    test('valida o intervalo de caracteres antes de enviar', () async {
      var requisicoes = 0;
      final controller = SuporteController(
        repository: SuporteRepository(
          client: MockClient((_) async {
            requisicoes++;
            return http.Response('{}', 200);
          }),
          token: () async => 'token',
          uid: () => 'uid-1',
        ),
      );

      for (final texto in ['', 'a', 'a' * 10001]) {
        await expectLater(
          controller.abrirChamado(
            categoria: 'duvida',
            assunto: 'Teste',
            mensagem: texto,
          ),
          throwsFormatException,
        );
        await expectLater(
          controller.enviarMensagem(chamadoId: 'c1', mensagem: texto),
          throwsFormatException,
        );
      }
      expect(requisicoes, 0);
    });

    test('aceita mensagem vazia quando há imagem anexada', () async {
      final repo = _RepositorioSuporteCaptura();
      final controller = SuporteController(repository: repo);
      final imagem = AnexoPreparado(
        bytes: Uint8List.fromList([1, 2, 3]),
        nomeArquivo: 'print.jpg',
        extensao: 'jpg',
        tipo: 'imagem',
        mimeType: 'image/jpeg',
      );

      await controller.abrirChamado(
        categoria: 'bug',
        assunto: 'Print',
        mensagem: '',
        imagens: [imagem],
      );
      await controller.enviarMensagem(
        chamadoId: 'c1',
        mensagem: '',
        imagens: [imagem],
      );

      expect(repo.mensagens, ['', '']);
      expect(repo.imagensPorEnvio, [1, 1]);
    });

    test('trata HTTP 429 e extrai erro/message do JSON', () async {
      final repo429 = SuporteRepository(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'erro': 'Limite de chamados atingido hoje.'}),
            429,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
        token: () async => 'token',
        uid: () => 'uid-1',
      );

      await expectLater(
        repo429.listarChamados(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 429)
              .having(
                (e) => e.mensagem,
                'mensagem',
                'Limite de chamados atingido hoje.',
              ),
        ),
      );

      final repo422 = SuporteRepository(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'message': 'Assunto muito curto.'}),
            422,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
        token: () async => 'token',
        uid: () => 'uid-1',
      );

      await expectLater(
        repo422.criarChamado(categoria: 'bug', assunto: 'Oi', mensagem: 'Erro'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 422)
              .having((e) => e.mensagem, 'mensagem', 'Assunto muito curto.'),
        ),
      );
    });

    test('rejeita mais de 4 imagens no SuporteController', () async {
      final controller = SuporteController(
        repository: SuporteRepository(
          client: MockClient((_) async => http.Response('{}', 200)),
          token: () async => 'token',
          uid: () => 'uid-1',
        ),
      );
      final cincoImagens = List.generate(
        5,
        (i) => AnexoPreparado(
          bytes: Uint8List.fromList([1, 2, 3]),
          nomeArquivo: 'p$i.jpg',
          extensao: 'jpg',
          tipo: 'imagem',
          mimeType: 'image/jpeg',
        ),
      );

      await expectLater(
        controller.abrirChamado(
          categoria: 'bug',
          assunto: 'Prints',
          mensagem: 'Teste',
          imagens: cincoImagens,
        ),
        throwsFormatException,
      );
    });
  });
}

class _RepositorioSuporteCaptura extends SuporteRepository {
  _RepositorioSuporteCaptura()
    : super(
        client: MockClient((_) async => http.Response('{}', 200)),
        token: () async => 'token',
        uid: () => 'uid-1',
      );

  final mensagens = <String>[];
  final imagensPorEnvio = <int>[];

  @override
  Future<SuporteChamadoModel> criarChamado({
    required String categoria,
    required String assunto,
    required String mensagem,
    List<AnexoPreparado> imagens = const [],
    void Function(double progresso)? aoProgredir,
  }) async {
    mensagens.add(mensagem);
    imagensPorEnvio.add(imagens.length);
    return SuporteChamadoModel.fromJson({
      'id': 'c1',
      'categoria': categoria,
      'assunto': assunto,
    });
  }

  @override
  Future<SuporteMensagemModel> enviarMensagem({
    required String chamadoId,
    required String mensagem,
    List<AnexoPreparado> imagens = const [],
    void Function(double progresso)? aoProgredir,
  }) async {
    mensagens.add(mensagem);
    imagensPorEnvio.add(imagens.length);
    return SuporteMensagemModel.fromJson({
      'id': 'm1',
      'autor': 'usuario',
      'texto': mensagem,
    });
  }
}
