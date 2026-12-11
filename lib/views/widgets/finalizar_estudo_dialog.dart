import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/controllers/timer_estudo_controller.dart';
import 'package:bizzu_concursos/theme/appCores.dart';

class FinalizarEstudoDialog extends StatefulWidget {
  final TimerEstudoController timerController;
  final MaterialEstudoController materialController;
  final String concursoId;
  final String materia;
  final String assunto;
  final String? revisaoId;
  final int minutos;

  const FinalizarEstudoDialog({
    super.key,
    required this.timerController,
    required this.materialController,
    required this.concursoId,
    required this.materia,
    required this.assunto,
    required this.revisaoId,
    required this.minutos,
  });

  @override
  State<FinalizarEstudoDialog> createState() => _FinalizarEstudoDialogState();
}

class _FinalizarEstudoDialogState extends State<FinalizarEstudoDialog> {
  late final TextEditingController _url;
  late final TextEditingController _titulo;
  late final FocusNode _urlFocus;
  late final FocusNode _tituloFocus;
  DateTime? _dataSelecionada;
  String _tipo = 'video';
  String? _erro;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController();
    _titulo = TextEditingController();
    _urlFocus = FocusNode();
    _tituloFocus = FocusNode();
  }

  @override
  void dispose() {
    _urlFocus.dispose();
    _tituloFocus.dispose();
    _url.dispose();
    _titulo.dispose();
    super.dispose();
  }

  void _fechar(bool? erroMaterial) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(erroMaterial);
  }

  Future<void> _selecionarData() async {
    final agora = DateTime.now();
    final selecionada = await showDatePicker(
      context: context,
      initialDate: _dataSelecionada ?? agora.add(const Duration(days: 1)),
      firstDate: agora,
      lastDate: agora.add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppCores.amareloBizzu,
            onPrimary: Colors.black,
            surface: Color(0xFF101820),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (selecionada != null && mounted) {
      setState(() => _dataSelecionada = selecionada);
    }
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    final link = _url.text.trim();
    if (link.isNotEmpty) {
      try {
        MaterialEstudoController.normalizarUrl(link);
      } on FormatException catch (erro) {
        setState(() => _erro = erro.message);
        return;
      }
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    final sucesso = await widget.timerController.salvarTempoDeEstudo(
      concursoId: widget.concursoId,
      materia: widget.materia,
      assunto: widget.assunto,
      minutosEstudados: widget.minutos,
      revisaoId: widget.revisaoId,
      dataProximaRevisao: _dataSelecionada,
    );
    if (!mounted) return;
    if (!sucesso) {
      setState(() {
        _salvando = false;
        _erro = 'Não foi possível salvar o estudo.';
      });
      return;
    }
    var erroMaterial = false;
    if (link.isNotEmpty) {
      try {
        await widget.materialController.salvarMaterial(
          materia: widget.materia,
          assunto: widget.assunto,
          concursoId: widget.concursoId,
          titulo: _titulo.text,
          url: link,
          tipo: _tipo,
        );
      } catch (_) {
        erroMaterial = true;
      }
    }
    if (mounted) _fechar(erroMaterial);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xFF101820),
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    title: const Text(
      'Finalizar estudo?',
      style: TextStyle(color: Colors.white),
    ),
    content: SizedBox(
      width: double.maxFinite,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Você estudou ${widget.minutos} minuto(s) de ${widget.materia}.\n'
              'Assunto: ${widget.assunto}',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              icon: const Icon(
                Icons.calendar_month,
                color: AppCores.amareloBizzu,
              ),
              label: Text(
                _dataSelecionada == null
                    ? 'Agendar próxima revisão (Opcional)'
                    : 'Revisão: ${_dataSelecionada!.day.toString().padLeft(2, '0')}/'
                          '${_dataSelecionada!.month.toString().padLeft(2, '0')}/'
                          '${_dataSelecionada!.year}',
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: const BorderSide(color: AppCores.amareloBizzu),
              ),
              onPressed: _salvando ? null : _selecionarData,
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Salvar link de estudo (opcional)',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              iconColor: AppCores.amareloBizzu,
              collapsedIconColor: Colors.white54,
              children: [
                TextField(
                  controller: _url,
                  focusNode: _urlFocus,
                  keyboardType: TextInputType.url,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Link (URL)',
                    hintText: 'https://...',
                    labelStyle: TextStyle(color: Colors.white70),
                    hintStyle: TextStyle(color: Colors.white38),
                  ),
                  onChanged: (_) {
                    if (_erro != null) setState(() => _erro = null);
                  },
                ),
                TextField(
                  controller: _titulo,
                  focusNode: _tituloFocus,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Título (opcional)',
                    hintText: 'Aula 04 - Crase',
                    labelStyle: TextStyle(color: Colors.white70),
                    hintStyle: TextStyle(color: Colors.white38),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children:
                      const {
                            'video': 'Vídeo',
                            'pdf': 'PDF',
                            'site': 'Curso / Site',
                            'outro': 'Outro',
                          }.entries
                          .map(
                            (opcao) => ChoiceChip(
                              label: Text(
                                opcao.value,
                                style: TextStyle(
                                  color: _tipo == opcao.key
                                      ? Colors.black
                                      : Colors.white70,
                                ),
                              ),
                              selected: _tipo == opcao.key,
                              selectedColor: AppCores.amareloBizzu,
                              backgroundColor: const Color(0xFF1B232E),
                              side: BorderSide(
                                color: _tipo == opcao.key
                                    ? AppCores.amareloBizzu
                                    : Colors.white24,
                              ),
                              onSelected: _salvando
                                  ? null
                                  : (_) => setState(() => _tipo = opcao.key),
                            ),
                          )
                          .toList(),
                ),
              ],
            ),
            if (_erro != null) ...[
              const SizedBox(height: 12),
              Text(_erro!, style: const TextStyle(color: Colors.redAccent)),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _salvando ? null : () => _fechar(null),
        child: const Text('Voltar', style: TextStyle(color: Colors.grey)),
      ),
      ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: AppCores.amareloBizzu),
        onPressed: _salvando ? null : _salvar,
        child: Text(
          _salvando ? 'Salvando...' : 'Salvar e Sair',
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ],
  );
}
