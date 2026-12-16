import 'package:flutter/material.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/controllers/timer_estudo_controller.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/views/widgets/finalizar_estudo_dialog.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class TimerEstudoView extends StatefulWidget {
  final String concursoId;
  final String materia;
  final String assunto;
  final String? revisaoId;

  const TimerEstudoView({
    super.key,
    required this.concursoId,
    required this.materia,
    required this.assunto,
    this.revisaoId,
  });

  @override
  State<TimerEstudoView> createState() => _TimerEstudoViewState();
}

class _TimerEstudoViewState extends State<TimerEstudoView>
    with WidgetsBindingObserver {
  final TimerEstudoController _controller = TimerEstudoController();
  final MaterialEstudoController _materialController =
      MaterialEstudoController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PlanoController.instance.addListener(_quandoPlanoMuda);
  }

  void _quandoPlanoMuda() {
    if (!PlanoController.instance.podeUsar('timerEstudos') && _controller.estaRodando) {
      _controller.pausarTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PlanoController.instance.removeListener(_quandoPlanoMuda);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.processarCicloDeVida(state);
  }

  void _verificarEExibirAlerta() {
    if (_controller.exibirAlertaFoco) {
      _controller.resetarAlerta();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Foco perdido! Cronômetro pausado.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              backgroundColor: Colors.redAccent,
              duration: Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      });
    }
  }

  Future<void> _finalizarEstudo() async {
    if (_controller.estaRodando) _controller.pausarTimer();
    final tempoEstudado = _controller.obterTempoTotal();
    final messenger = ScaffoldMessenger.of(context);
    final erroMaterial = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => FinalizarEstudoDialog(
        timerController: _controller,
        materialController: _materialController,
        concursoId: widget.concursoId,
        materia: widget.materia,
        assunto: widget.assunto,
        revisaoId: widget.revisaoId,
        minutos: tempoEstudado.inMinutes,
      ),
    );
    if (!mounted || erroMaterial == null) return;
    Navigator.of(context).pop(tempoEstudado);
    if (erroMaterial) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Estudo salvo, mas não foi possível salvar o link.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        _verificarEExibirAlerta();

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            if (_controller.obterTempoTotal().inSeconds > 0) {
              _finalizarEstudo();
            } else {
              Navigator.pop(context);
            }
          },
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: const Color(0xFF02080C),
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: AppCores.amareloBizzu),
              title: const Text(
                'Foco nos Estudos',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              centerTitle: true,
            ),
            body: SafeArea(
              top: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF101820),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            widget.materia,
                            style: const TextStyle(
                              color: AppCores.amareloBizzu,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.assunto,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 64),
                    Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppCores.amareloBizzu,
                          width: 3,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _controller.formatarTempo(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 64),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (!_controller.estaRodando &&
                            _controller.obterTempoTotal().inSeconds > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 24),
                            child: FloatingActionButton(
                              heroTag: 'btn_stop',
                              onPressed: _finalizarEstudo,
                              backgroundColor: Colors.redAccent,
                              child: const Icon(
                                Icons.stop,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                          ),
                        FloatingActionButton(
                          heroTag: 'btn_play_pause',
                          onPressed: () {
                            if (!PlanoController.instance.podeUsar('timerEstudos')) {
                              UpgradeProBottomSheet.exibir(context,
                                tituloRecurso: 'Timer de estudos',
                                descricaoBloqueio: 'O cronômetro não está incluído no seu plano atual.');
                              return;
                            }
                            if (_controller.estaRodando) {
                              _controller.pausarTimer();
                            } else {
                              _controller.iniciarTimer();
                            }
                          },
                          backgroundColor: AppCores.amareloBizzu,
                          child: Icon(
                            _controller.estaRodando
                                ? Icons.pause
                                : Icons.play_arrow,
                            color: Colors.black,
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
