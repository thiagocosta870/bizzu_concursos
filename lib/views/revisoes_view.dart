import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/controllers/revisao_controller.dart';
import 'package:bizzu_concursos/views/timer_estudo_view.dart';

class RevisoesView extends StatefulWidget {
  const RevisoesView({super.key});

  @override
  State<RevisoesView> createState() => _RevisoesViewState();
}

class _RevisoesViewState extends State<RevisoesView> {
  final RevisaoController _controller = RevisaoController();
  DateTime _dataSelecionada = DateTime.now();
  final Set<String> _excluindoIds = {};

  bool _isHoje(DateTime data) {
    final hoje = DateTime.now();
    return data.year == hoje.year &&
        data.month == hoje.month &&
        data.day == hoje.day;
  }

  String _formatarDataVisual(DateTime data) {
    if (_isHoje(data)) return 'Hoje';
    return '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';
  }

  Widget _buildEmptyState() {
    final isHoje = _isHoje(_dataSelecionada);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isHoje ? Icons.task_alt : Icons.event_busy,
            size: 72,
            color: Colors.grey,
          ),
          const SizedBox(height: 24),
          Text(
            isHoje ? 'Tudo em dia!' : 'Nenhuma revisão registrada neste dia.',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isHoje
                ? 'Quando você estudar um assunto, ele aparecerá aqui nos dias exatos que você configurar para revisar.'
                : 'Não há revisões para a data selecionada.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 16,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarConclusao(String id, String assunto) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: const Text(
          'Concluir Revisão?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Deseja marcar a revisão de "$assunto" como concluída?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppCores.amareloBizzu,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Concluir',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmou != true || !mounted) return;

    try {
      await _controller.concluirRevisao(id);
    } catch (_) {
      _mostrarErro('Não foi possível concluir a revisão.');
      return;
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Revisão concluída!'),
        backgroundColor: const Color(0xFF2C3E50),
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        action: SnackBarAction(
          label: 'DESFAZER',
          textColor: AppCores.amareloBizzu,
          onPressed: () async {
            await _reabrirRevisao(id);
          },
        ),
      ),
    );
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _reabrirRevisao(String id) async {
    try {
      await _controller.desfazerConclusao(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Revisão reaberta!')));
    } catch (_) {
      _mostrarErro('Não foi possível reabrir a revisão.');
    }
  }

  Future<bool> _confirmarExclusao() async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: const Text(
          'Apagar revisão?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Tem certeza que deseja excluir esta revisão?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Apagar',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmou == true;
  }

  Future<void> _excluirRevisao(String id) async {
    setState(() => _excluindoIds.add(id));
    try {
      await _controller.excluirRevisao(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Revisão apagada.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _excluindoIds.remove(id));
      _mostrarErro('Não foi possível apagar a revisão.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Minhas Revisões',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(
                    Icons.calendar_month,
                    color: AppCores.amareloBizzu,
                  ),
                  label: Text(
                    _formatarDataVisual(_dataSelecionada),
                    style: const TextStyle(
                      color: AppCores.amareloBizzu,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  onPressed: () async {
                    final hoje = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dataSelecionada,
                      firstDate: DateTime(
                        hoje.year,
                        hoje.month,
                        hoje.day,
                      ).subtract(const Duration(days: 90)),
                      lastDate: hoje.add(const Duration(days: 365)),
                      builder: (context, child) {
                        return Theme(
                          data: ThemeData.dark().copyWith(
                            colorScheme: const ColorScheme.dark(
                              primary: AppCores.amareloBizzu,
                              onPrimary: Colors.black,
                              surface: Color(0xFF101820),
                              onSurface: Colors.white,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (picked != null && mounted) {
                      setState(() => _dataSelecionada = picked);
                    }
                  },
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream: _controller.streamRevisoesPorData(_dataSelecionada),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Erro ao carregar',
                      style: TextStyle(color: Colors.red),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator.adaptive(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppCores.amareloBizzu,
                      ),
                    ),
                  );
                }

                final docs =
                    snapshot.data
                        ?.where((doc) => !_excluindoIds.contains(doc.id))
                        .toList() ??
                    [];

                if (docs.isEmpty) {
                  return _buildEmptyState();
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.swipe_left,
                            color: Colors.white38,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Deslize para a esquerda para apagar',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final data = docs[index].data();
                          final id = docs[index].id;
                          final concluida = data['concluido'] == true;
                          final dataAgendada =
                              DateTime.fromMillisecondsSinceEpoch(
                                data['dataAgendada'] as int,
                              );
                          final atrasada =
                              _isHoje(_dataSelecionada) &&
                              dataAgendada.isBefore(
                                DateTime(
                                  _dataSelecionada.year,
                                  _dataSelecionada.month,
                                  _dataSelecionada.day,
                                ),
                              );

                          return Dismissible(
                            key: Key(id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) => _confirmarExclusao(),
                            onDismissed: (_) => _excluirRevisao(id),
                            background: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Material(
                                color: const Color(0xFF101820),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: concluida
                                        ? Colors.white12
                                        : AppCores.amareloBizzu,
                                  ),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  title: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        data['materia'] as String? ?? '',
                                        style: TextStyle(
                                          color: concluida
                                              ? Colors.white54
                                              : AppCores.amareloBizzu,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (concluida)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.08,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Text(
                                            'Concluída',
                                            style: TextStyle(
                                              color: Colors.white54,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          data['assunto'] as String? ?? '',
                                          style: TextStyle(
                                            color: concluida
                                                ? Colors.white54
                                                : Colors.white,
                                            fontSize: 16,
                                            decoration: concluida
                                                ? TextDecoration.lineThrough
                                                : null,
                                            decorationColor: concluida
                                                ? Colors.white54
                                                : null,
                                          ),
                                        ),
                                        if (atrasada) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            'Agendada para ${_formatarDataVisual(dataAgendada)}',
                                            style: const TextStyle(
                                              color: Colors.white38,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.play_circle_outline,
                                          color: Colors.white,
                                          size: 28,
                                        ),
                                        tooltip: 'Revisar Agora',
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  TimerEstudoView(
                                                    concursoId:
                                                        data['concursoId']
                                                            as String? ??
                                                        '',
                                                    materia:
                                                        data['materia']
                                                            as String? ??
                                                        '',
                                                    assunto:
                                                        data['assunto']
                                                            as String? ??
                                                        '',
                                                    revisaoId: id,
                                                  ),
                                            ),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          concluida
                                              ? Icons.check_circle
                                              : Icons.check_circle_outline,
                                          color: concluida
                                              ? Colors.greenAccent
                                              : AppCores.amareloBizzu,
                                          size: 28,
                                        ),
                                        tooltip: concluida
                                            ? 'Reabrir revisão'
                                            : 'Marcar como feito',
                                        onPressed: () => concluida
                                            ? _reabrirRevisao(id)
                                            : _confirmarConclusao(
                                                id,
                                                data['assunto'] as String? ??
                                                    '',
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
