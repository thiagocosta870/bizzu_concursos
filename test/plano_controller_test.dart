import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/models/plano_model.dart';
import 'package:bizzu_concursos/models/repositories/plano_repository.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class _PlanoRepositoryFake extends PlanoRepository {
  final configs = StreamController<ConfigPlanosModel>.broadcast(sync: true);
  final usuarios = StreamController<Map<String, dynamic>>.broadcast(sync: true);

  @override
  Stream<ConfigPlanosModel> observarConfigPlanos() => configs.stream;

  @override
  Stream<Map<String, dynamic>> observarDadosPlanoUsuario(String uid) =>
      usuarios.stream;

  Future<void> fechar() async {
    await configs.close();
    await usuarios.close();
  }
}

void main() {
  test('lê também os nomes usados pelo painel administrativo', () {
    final config = ConfigPlanosModel.fromMap({
      'gratis': {
        'recursos': {'cronometro': false, 'centralMateriais': false},
        'limites': {'concursosAtivos': 3},
      },
    });
    expect(config.free.recursos.timerEstudos, isFalse);
    expect(config.free.recursos.materiaisEstudo, isFalse);
    expect(config.free.limites.concursosAtivos, 3);
  });

  test('resolve free, pro ativo e pro expirado', () {
    final config = ConfigPlanosModel.padrao();
    final agora = DateTime.utc(2026, 12, 15);
    expect(
      EstadoPlanoUsuarioModel.resolver({}, config, agora: agora).planoEfetivo,
      'free',
    );
    expect(
      EstadoPlanoUsuarioModel.resolver(
        {
          'plano': 'pro',
          'planoStatus': 'ativo',
          'planoExpiraEm': '2026-12-16T00:00:00Z',
        },
        config,
        agora: agora,
      ).ehPro,
      isTrue,
    );
    final expirado = EstadoPlanoUsuarioModel.resolver(
      {
        'plano': 'pro',
        'planoStatus': 'ativo',
        'planoExpiraEm': '2026-12-14T00:00:00Z',
      },
      config,
      agora: agora,
    );
    expect(expirado.ehPro, isFalse);
    expect(expirado.expirado, isTrue);
    expect(
      EstadoPlanoUsuarioModel.resolver(
        {'plano': 'pro', 'planoStatus': 'cancelado'},
        config,
        agora: agora,
      ).ehPro,
      isFalse,
    );
  });

  test('atualiza recursos, limites e status em tempo real', () async {
    final repo = _PlanoRepositoryFake();
    final plano = PlanoController(repository: repo);
    plano.vincularUsuario('u1');
    repo.usuarios.add({'plano': 'pro', 'planoStatus': 'ativo'});
    expect(plano.ehPro, isTrue);
    expect(plano.podeUsar('dashboardCompleto'), isTrue);
    final atualizado = ConfigPlanosModel.fromMap({
      'pro': {
        'precoMensal': 39.90,
        'recursos': {'dashboardCompleto': false},
        'limites': {'concursosAtivos': 2, 'anexosPorMaterial': 3},
      },
    });
    repo.configs.add(atualizado);
    expect(plano.podeUsar('dashboardCompleto'), isFalse);
    expect(plano.limiteAnexosMaterial, 3);
    expect(plano.precoProFormatado, 'R\$ 39,90/mês');
    expect(plano.podeCriarNovoConcurso(2), isFalse);
    repo.usuarios.add({'plano': 'free'});
    expect(plano.ehPro, isFalse);
    plano.vincularUsuario(null);
    expect(plano.ehPro, isFalse);
    plano.dispose();
    await repo.fechar();
  });

  test('limite de concursos numérico e ilimitado', () {
    final repo = _PlanoRepositoryFake();
    final plano = PlanoController(repository: repo);
    plano.vincularUsuario('u1');
    expect(plano.podeCriarNovoConcurso(1), isFalse);
    repo.usuarios.add({'plano': 'pro', 'planoStatus': 'ativo'});
    expect(plano.podeCriarNovoConcurso(100), isTrue);
    plano.dispose();
    repo.fechar();
  });

  testWidgets('abre paywall e atualiza preço exibido', (tester) async {
    final repo = _PlanoRepositoryFake();
    final plano = PlanoController(repository: repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => UpgradeProBottomSheet(
                  tituloRecurso: 'Dashboard completo',
                  descricaoBloqueio: 'Recurso bloqueado',
                  controller: plano,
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
    expect(find.text('Dashboard completo'), findsWidgets);
    expect(find.text('R\$ 29,99/mês'), findsOneWidget);
    plano.vincularUsuario('u1');
    repo.configs.add(
      ConfigPlanosModel.fromMap({
        'pro': {'precoMensal': 49.90},
      }),
    );
    await tester.pump();
    expect(find.text('R\$ 49,90/mês'), findsOneWidget);
    await tester.tap(find.text('Agora não'));
    await tester.pumpAndSettle();
    expect(find.byType(UpgradeProBottomSheet), findsNothing);
    plano.dispose();
    await repo.fechar();
  });
}
