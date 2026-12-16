import 'package:flutter/material.dart';
import 'package:bizzu_concursos/models/repositories/cadastro_repository.dart';
import 'package:bizzu_concursos/views/widgets/aceite_termos_dialog.dart';

class AceiteTermosGate extends StatefulWidget {
  final String uid;
  final bool contaSocialNova;
  final Future<void> Function() aoSair;
  final Widget child;
  final CadastroRepository? repository;

  const AceiteTermosGate({
    super.key,
    required this.uid,
    required this.contaSocialNova,
    required this.aoSair,
    required this.child,
    this.repository,
  });

  @override
  State<AceiteTermosGate> createState() => _AceiteTermosGateState();
}

class _AceiteTermosGateState extends State<AceiteTermosGate> {
  late final CadastroRepository _repository =
      widget.repository ?? CadastroRepository();
  bool _liberado = false;
  bool _carregando = true;
  bool _modalAberto = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _verificar();
  }

  Future<void> _verificar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      if (await _repository.possuiAceite(widget.uid)) {
        if (mounted) setState(() => _liberado = true);
        return;
      }
      if (!mounted) return;
      setState(() => _carregando = false);
      WidgetsBinding.instance.addPostFrameCallback((_) => _solicitarAceite());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível verificar o aceite. Tente novamente.';
      });
    }
  }

  Future<void> _solicitarAceite() async {
    if (!mounted || _modalAberto || _liberado) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _modalAberto = true;
    final aceitou = await AceiteTermosDialog.solicitar(
      context,
      contaSocialNova: widget.contaSocialNova,
    );
    _modalAberto = false;
    if (!mounted) return;
    // Só encerra a sessão quando o usuário recusar explicitamente no modal.
    // Se o dialog foi fechado por troca de rota (resultado null), não desloga.
    if (aceitou == null) return;
    if (!aceitou) {
      await widget.aoSair();
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      await _repository.registrarAceite(widget.uid);
      if (mounted) setState(() => _liberado = true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível salvar o aceite. Tente novamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_liberado) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: _carregando
              ? const CircularProgressIndicator.adaptive()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_erro ?? 'Confirme os termos para continuar.'),
                    if (_erro != null)
                      TextButton(
                        onPressed: _verificar,
                        child: const Text('Tentar novamente'),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
