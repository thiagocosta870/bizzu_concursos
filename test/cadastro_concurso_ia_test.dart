import 'dart:convert';
import 'dart:typed_data';
import 'package:bizzu_concursos/controllers/cadastro_concurso_ia_controller.dart';
import 'package:bizzu_concursos/models/repositories/edital_ia_repository.dart';
import 'package:bizzu_concursos/models/repositories/edital_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('envia Bearer e interpreta cargos e matérias', () async {
    final caminhos = <String>[];
    final cliente = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer token-teste');
      expect(request.headers['Content-Type'], 'application/json');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['pdfBase64'], 'cGRm');
      caminhos.add(request.url.path);
      if (request.url.path.endsWith('/cargos')) {
        expect(body['fileName'], 'edital.pdf');
        return http.Response(
          jsonEncode({
            'orgao': 'Órgão',
            'dataProva': '',
            'cargos': [
              {'nome': 'Cargo', 'nivel': 'Superior'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      expect(body['cargoAlvo'], 'Cargo');
      return http.Response(
        jsonEncode({
          'orgao': 'Órgão',
          'cargo': 'Cargo',
          'nivel': 'Superior',
          'dataProva': '',
          'materias': [
            {
              'nome': 'Direito',
              'assuntos': ['Lei'],
            },
          ],
          'avisosCompletude': [],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final repo = EditalIaRepository(
      client: cliente,
      token: () async => 'token-teste',
    );
    expect(
      (await repo.buscarCargos('cGRm', 'edital.pdf'))['cargos'],
      isNotEmpty,
    );
    expect(
      (await repo.extrairCargo('cGRm', 'edital.pdf', 'Cargo'))['materias'],
      isNotEmpty,
    );
    expect(caminhos, [
      '/usuarios/editais/ia/cargos',
      '/usuarios/editais/ia/extrair-cargo',
    ]);
  });

  test('recusa PDF acima do limite', () {
    expect(
      () => EditalIaRepository.codificarPdf(
        Uint8List(EditalIaRepository.maxPdfBytes + 1),
      ),
      throwsA(isA<ApiException>()),
    );
  });

  test('traduz 429 com USER_AI_DAILY_LIMIT em limite diário', () async {
    for (final corpo in [
      jsonEncode({'codigo': 'USER_AI_DAILY_LIMIT'}),
      jsonEncode({'code': 'USER_AI_DAILY_LIMIT'}),
    ]) {
      final repo = EditalIaRepository(
        client: MockClient((_) async => http.Response(corpo, 429)),
        token: () async => 'token',
      );
      await expectLater(
        repo.buscarCargos('cGRm', 'edital.pdf'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 429)
              .having(
                (e) => e.mensagem,
                'mensagem',
                'Limite diário de extrações com IA atingido. Tente novamente amanhã.',
              ),
        ),
      );
    }
  });

  test('429 sem USER_AI_DAILY_LIMIT usa mensagem da API ou fallback ocupado', () async {
    final repoComMensagem = EditalIaRepository(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'codigo': 'RATE_LIMIT_EXTERNO',
            'erro': 'Muitas requisições no provedor de IA. Tente em 10 segundos.',
          }),
          429,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      token: () async => 'token',
    );
    await expectLater(
      repoComMensagem.buscarCargos('cGRm', 'edital.pdf'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 429)
            .having(
              (e) => e.mensagem,
              'mensagem',
              'Muitas requisições no provedor de IA. Tente em 10 segundos.',
            ),
      ),
    );

    final repoSemMensagem = EditalIaRepository(
      client: MockClient((_) async => http.Response('Too Many Requests', 429)),
      token: () async => 'token',
    );
    await expectLater(
      repoSemMensagem.buscarCargos('cGRm', 'edital.pdf'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 429)
            .having(
              (e) => e.mensagem,
              'mensagem',
              'O serviço de IA está temporariamente ocupado. Aguarde alguns segundos e tente novamente.',
            ),
      ),
    );
  });

  test('503 com GEMINI_INDISPONIVEL prioriza mensagem da API ou fallback ocupado', () async {
    final repoComMensagem = EditalIaRepository(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'codigo': 'GEMINI_INDISPONIVEL',
            'erro': 'A IA está temporariamente indisponível. Tente em instantes.',
          }),
          503,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      token: () async => 'token',
    );
    await expectLater(
      repoComMensagem.extrairCargo('cGRm', 'edital.pdf', 'Cargo'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 503)
            .having(
              (e) => e.mensagem,
              'mensagem',
              'A IA está temporariamente indisponível. Tente em instantes.',
            ),
      ),
    );

    final repoSemMensagem = EditalIaRepository(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'codigo': 'GEMINI_INDISPONIVEL'}),
          503,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      token: () async => 'token',
    );
    await expectLater(
      repoSemMensagem.extrairCargo('cGRm', 'edital.pdf', 'Cargo'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 503)
            .having(
              (e) => e.mensagem,
              'mensagem',
              'O serviço de IA está temporariamente ocupado. Aguarde alguns segundos e tente novamente.',
            ),
      ),
    );
  });

  test('extrai mensagem amigável do campo erro em HTTP 422', () async {
    final repo = EditalIaRepository(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'erro': 'PDF não parece ser um edital de concurso.'}),
          422,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      token: () async => 'token',
    );
    await expectLater(
      repo.buscarCargos('cGRm', 'edital.pdf'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 422)
            .having(
              (e) => e.mensagem,
              'mensagem',
              'PDF não parece ser um edital de concurso.',
            ),
      ),
    );
  });

  test('extrai mensagem amigável do campo message em erro HTTP', () async {
    final repo = EditalIaRepository(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'message': 'Arquivo PDF corrompido.'}),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      token: () async => 'token',
    );
    await expectLater(
      repo.extrairCargo('cGRm', 'edital.pdf', 'Cargo'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 400)
            .having((e) => e.mensagem, 'mensagem', 'Arquivo PDF corrompido.'),
      ),
    );
  });

  test('usa fallback HTTP XXX quando corpo não tem mensagem', () async {
    final repo = EditalIaRepository(
      client: MockClient((_) async => http.Response('Internal Error', 502)),
      token: () async => 'token',
    );
    await expectLater(
      repo.buscarCargos('cGRm', 'edital.pdf'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 502)
            .having(
              (e) => e.mensagem,
              'mensagem',
              'Falha na extração (HTTP 502).',
            ),
      ),
    );
  });

  test('controller retém PDF e cargo para nova tentativa', () async {
    var tentativas = 0;
    final repo = _RepoFake(() => tentativas++);
    final controller = CadastroConcursoIaController(repository: repo);
    await controller.selecionarPdf(Uint8List.fromList([1, 2]), 'edital.pdf');
    await expectLater(
      controller.extrair('Cargo'),
      throwsA(isA<ApiException>()),
    );
    expect(controller.pdfBase64, isNotNull);
    expect(controller.cargoAlvo, 'Cargo');
    await controller.extrair('Cargo');
    expect(controller.detalhes!['materias'], isNotEmpty);
    expect(tentativas, 2);
  });
}

class _RepoFake extends EditalIaRepository {
  final void Function() tentativa;
  int chamadas = 0;
  _RepoFake(this.tentativa);
  @override
  Future<Map<String, dynamic>> buscarCargos(String pdf, String nome) async => {
    'cargos': [
      {'nome': 'Cargo'},
    ],
  };
  @override
  Future<Map<String, dynamic>> extrairCargo(
    String pdf,
    String nome,
    String cargo,
  ) async {
    tentativa();
    if (chamadas++ == 0) throw const ApiException('Timeout');
    return {
      'materias': [
        {
          'nome': 'Direito',
          'assuntos': ['Lei'],
        },
      ],
    };
  }
}
