import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class MeuPlanoView extends StatelessWidget {
  const MeuPlanoView({super.key});

  String _validade(DateTime? data) => data == null
      ? 'Vitalício'
      : 'Válido até ${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}';

  @override
  Widget build(BuildContext context) {
    final plano = PlanoController.instance;
    return ListenableBuilder(
      listenable: plano,
      builder: (context, _) {
        final estado = plano.estado;
        final free = estado.configPlanos.free;
        final pro = estado.configPlanos.pro;
        return Scaffold(
          backgroundColor: const Color(0xFF02080C),
          appBar: AppBar(
            title: const Text('Meu Plano'),
            backgroundColor: const Color(0xFF101820),
            foregroundColor: Colors.white,
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: estado.ehPro
                        ? AppCores.amareloBizzu.withValues(alpha: 0.16)
                        : const Color(0xFF101820),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: estado.ehPro
                          ? AppCores.amareloBizzu
                          : Colors.white12,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        estado.ehPro ? 'BIZZU PRO' : 'GRÁTIS',
                        style: const TextStyle(
                          color: AppCores.amareloBizzu,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        estado.definicaoAtual.descricao,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (estado.ehPro) ...[
                        const SizedBox(height: 8),
                        Text(
                          _validade(estado.planoExpiraEm),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ] else if (estado.expirado) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Seu acesso Pro expirou.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Incluído no seu plano',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...estado.definicaoAtual.recursos.itens.entries
                    .where((e) => e.value)
                    .map(
                      (e) => ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.check,
                          color: AppCores.amareloBizzu,
                        ),
                        title: Text(
                          e.key,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                    ),
                const SizedBox(height: 20),
                const Text(
                  'Grátis vs. Bizzu Pro',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                _comparativo('Recurso', free.nome, pro.nome, cabecalho: true),
                _comparativo(
                  'Preço mensal',
                  'R\$ ${free.precoMensal.toStringAsFixed(2).replaceAll('.', ',')}',
                  plano.precoProFormatado,
                ),
                ...free.recursos.itens.keys.map(
                  (rotulo) => _comparativo(
                    rotulo,
                    free.recursos.itens[rotulo]! ? '✓' : '—',
                    pro.recursos.itens[rotulo]! ? '✓' : '—',
                  ),
                ),
                _comparativo(
                  'Concursos ativos',
                  _limite(free.limites.concursosAtivos),
                  _limite(pro.limites.concursosAtivos),
                ),
                _comparativo(
                  'IA: listar cargos/dia',
                  _limite(free.limites.iaListarCargosDia),
                  _limite(pro.limites.iaListarCargosDia),
                ),
                _comparativo(
                  'IA: extrair cargo/dia',
                  _limite(free.limites.iaExtrairCargoDia),
                  _limite(pro.limites.iaExtrairCargoDia),
                ),
                _comparativo(
                  'Anexos por material',
                  '${free.limites.anexosPorMaterial}',
                  '${pro.limites.anexosPorMaterial}',
                ),
                if (!estado.ehPro) ...[
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppCores.amareloBizzu,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () => UpgradeProBottomSheet.exibir(
                      context,
                      tituloRecurso: 'Bizzu Pro',
                      descricaoBloqueio:
                          'Veja os recursos e fale com o suporte para ativar.',
                    ),
                    child: Text(
                      'Quero ser Bizzu Pro • ${plano.precoProFormatado}',
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _limite(int valor) => valor == -1 ? 'Ilimitado' : '$valor';

  Widget _comparativo(
    String rotulo,
    String gratis,
    String pro, {
    bool cabecalho = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Colors.white12)),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(
            rotulo,
            style: TextStyle(
              color: cabecalho ? AppCores.amareloBizzu : Colors.white70,
              fontWeight: cabecalho ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            gratis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            pro,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppCores.amareloBizzu),
          ),
        ),
      ],
    ),
  );
}
