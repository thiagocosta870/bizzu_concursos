import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/suporte_view.dart';

class UpgradeProBottomSheet extends StatelessWidget {
  final String tituloRecurso;
  final String descricaoBloqueio;
  final PlanoController? controller;

  const UpgradeProBottomSheet({
    super.key,
    required this.tituloRecurso,
    required this.descricaoBloqueio,
    this.controller,
  });

  static Future<void> exibir(
    BuildContext context, {
    required String tituloRecurso,
    required String descricaoBloqueio,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF101820),
    builder: (_) => UpgradeProBottomSheet(
      tituloRecurso: tituloRecurso,
      descricaoBloqueio: descricaoBloqueio,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final plano = controller ?? PlanoController.instance;
    return ListenableBuilder(
      listenable: plano,
      builder: (context, _) {
        final beneficios = plano.configPlanos.pro.recursos.itens.entries
            .where((item) => item.value)
            .map((item) => item.key)
            .toList();
        final limites = plano.configPlanos.pro.limites;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.workspace_premium,
                    color: AppCores.amareloBizzu,
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tituloRecurso,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    descricaoBloqueio,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    plano.precoProFormatado,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppCores.amareloBizzu,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...beneficios.map(
                    (beneficio) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: AppCores.amareloBizzu,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              beneficio,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Concursos: ${limites.concursosAtivos == -1 ? 'ilimitados' : limites.concursosAtivos} • Anexos por material: ${limites.anexosPorMaterial}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppCores.amareloBizzu,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      navigator.push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const SuporteView(solicitarPlano: true),
                        ),
                      );
                    },
                    child: Text(
                      plano.ehPro ? 'Falar com suporte' : 'Quero ser Bizzu Pro',
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Para solicitar ativação e informações sobre Pix, fale com o suporte. Nenhuma cobrança será feita nesta tela.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Agora não',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class PlanoBloqueioCard extends StatelessWidget {
  final String titulo;
  final String descricao;

  const PlanoBloqueioCard({
    super.key,
    required this.titulo,
    required this.descricao,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF101820),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline,
              color: AppCores.amareloBizzu,
              size: 38,
            ),
            const SizedBox(height: 12),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              descricao,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppCores.amareloBizzu,
                foregroundColor: Colors.black,
              ),
              onPressed: () => UpgradeProBottomSheet.exibir(
                context,
                tituloRecurso: titulo,
                descricaoBloqueio: descricao,
              ),
              child: const Text('Ver Bizzu Pro'),
            ),
          ],
        ),
      ),
    ),
  );
}
