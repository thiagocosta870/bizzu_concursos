import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/suporte_controller.dart';
import 'package:bizzu_concursos/models/suporte_chamado_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/suporte_detalhe_view.dart';
import 'package:bizzu_concursos/views/widgets/novo_chamado_bottom_sheet.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';

class SuporteView extends StatefulWidget {
  final SuporteController? controller;
  final bool solicitarPlano;

  const SuporteView({super.key, this.controller, this.solicitarPlano = false});

  @override
  State<SuporteView> createState() => _SuporteViewState();
}

class _SuporteViewState extends State<SuporteView> {
  static const _faq = <(String, String)>[
    (
      'Como funciona o cronômetro de estudos?',
      'Escolha um assunto no seu concurso e inicie o cronômetro. Ao finalizar, o tempo estudado é salvo no seu histórico e você pode agendar revisões e vincular materiais.',
    ),
    (
      'Como cadastrar um edital com IA (PDF)?',
      'Em "Novo concurso", toque em "Cadastrar com IA (PDF)", selecione um edital em PDF de até 3,2 MB, escolha o cargo desejado e revise as matérias e assuntos extraídos antes de salvar.',
    ),
    (
      'Como funcionam os materiais e anexos na nuvem?',
      'Em "Meus Materiais", você pode salvar links ou anexar PDFs, arquivos ZIP e várias imagens (até 5 MB por arquivo). Os anexos ficam salvos com segurança na nuvem e em cache local para abrir mais rápido.',
    ),
    (
      'Como funciona minha privacidade e exclusão de conta (LGPD)?',
      'Seus dados, anexos e chamados ficam protegidos na sua conta. No Perfil, você pode consultar a Política de Privacidade e solicitar a exclusão definitiva da conta e de todos os arquivos armazenados.',
    ),
  ];

  late final SuporteController _controller =
      widget.controller ?? SuporteController();
  List<SuporteChamadoModel> _chamados = [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregarChamados();
  }

  Future<void> _carregarChamados() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final lista = await _controller.listarChamados();
      if (!mounted) return;
      setState(() {
        _chamados = lista;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = SuporteController.descreverErro(e);
      });
    }
  }

  Future<void> _abrirNovoChamado() async {
    final criado = await showModalBottomSheet<SuporteChamadoModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF101820),
      builder: (_) => NovoChamadoBottomSheet(controller: _controller),
    );
    if (criado != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chamado enviado com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
      await _carregarChamados();
    }
  }

  Future<void> _abrirDetalhe(SuporteChamadoModel chamado) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SuporteDetalheView(
          chamadoId: chamado.id,
          chamadoInicial: chamado,
          controller: _controller,
        ),
      ),
    );
    if (mounted) {
      await _carregarChamados();
    }
  }

  Color _corStatus(String status) => switch (status) {
    'respondido' => AppCores.amareloBizzu,
    'resolvido' => Colors.greenAccent,
    _ => const Color(0xFF4FC3F7),
  };

  String _formatarData(DateTime? data) {
    if (data == null) return '';
    final d = data.day.toString().padLeft(2, '0');
    final m = data.month.toString().padLeft(2, '0');
    final a = data.year;
    return '$d/$m/$a';
  }

  Widget _construirFaq() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Perguntas Frequentes',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        ..._faq.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                backgroundColor: const Color(0xFF101820),
                collapsedBackgroundColor: const Color(0xFF101820),
                iconColor: AppCores.amareloBizzu,
                collapsedIconColor: const Color(0xFFB8C4CE),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: AppCores.amareloBizzu.withValues(alpha: 0.5),
                  ),
                ),
                collapsedShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Colors.white12),
                ),
                title: Text(
                  item.$1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Text(
                      item.$2,
                      style: const TextStyle(
                        color: Color(0xFFB8C4CE),
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _construirCardChamado(SuporteChamadoModel chamado) {
    final corStatus = _corStatus(chamado.status);
    final destaque = chamado.naoLidoUsuario;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: destaque
            ? AppCores.amareloBizzu.withValues(alpha: 0.08)
            : const Color(0xFF101820),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: destaque
              ? AppCores.amareloBizzu.withValues(alpha: 0.65)
              : Colors.white12,
          width: destaque ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _abrirDetalhe(chamado),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: corStatus.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: corStatus.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      chamado.statusLabel,
                      style: TextStyle(
                        color: corStatus,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      chamado.categoriaLabel,
                      style: const TextStyle(
                        color: Color(0xFFB8C4CE),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (chamado.totalAnexos > 0) ...[
                    const Icon(
                      Icons.attach_file,
                      size: 14,
                      color: AppCores.amareloBizzu,
                    ),
                    Text(
                      '${chamado.totalAnexos}',
                      style: const TextStyle(
                        color: AppCores.amareloBizzu,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (chamado.atualizadoEm != null)
                    Text(
                      _formatarData(chamado.atualizadoEm),
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (destaque) ...[
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: const BoxDecoration(
                        color: AppCores.amareloBizzu,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                  Expanded(
                    child: Text(
                      chamado.assunto.isEmpty
                          ? 'Sem assunto'
                          : chamado.assunto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (chamado.ultimaMensagem.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  chamado.ultimaMensagem,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFB8C4CE),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF02080C),
      appBar: AppBar(
        backgroundColor: AppCores.fundoPrimario,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Ajuda e Suporte',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirNovoChamado,
        backgroundColor: AppCores.amareloBizzu,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: const Text(
          'Novo chamado',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppCores.amareloBizzu,
          backgroundColor: const Color(0xFF101820),
          onRefresh: _carregarChamados,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              if (widget.solicitarPlano)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF101820),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppCores.amareloBizzu)),
                  child: const Text(
                    'Quer ativar o Bizzu Pro? Abra um novo chamado e pergunte sobre ativação e Pix. A equipe responderá por aqui.',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ListenableBuilder(
                listenable: PlanoController.instance,
                builder: (context, _) => PlanoController.instance.podeUsar('suportePrioritario')
                    ? Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppCores.amareloBizzu.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppCores.amareloBizzu),
                        ),
                        child: const Text('Atendimento Prioritário Pro',
                          style: TextStyle(color: AppCores.amareloBizzu, fontWeight: FontWeight.bold)),
                      )
                    : const SizedBox.shrink(),
              ),
              _construirFaq(),
              const SizedBox(height: 20),
              const Text(
                'Meus Chamados',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              if (_carregando)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppCores.amareloBizzu,
                    ),
                  ),
                )
              else if (_erro != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _erro!,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppCores.amareloBizzu,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: _carregarChamados,
                        child: const Text(
                          'Tentar novamente',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_chamados.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101820),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.support_agent,
                        size: 40,
                        color: AppCores.amareloBizzu,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Você ainda não abriu nenhum chamado.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Toque em "+ Novo chamado" para falar com a equipe e enviar prints se precisar.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFB8C4CE),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ..._chamados.map(_construirCardChamado),
            ],
          ),
        ),
      ),
    );
  }
}
