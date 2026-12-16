import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/suporte_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/repositories/suporte_repository.dart';
import 'package:bizzu_concursos/models/suporte_chamado_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/widgets/visualizador_imagem_view.dart';

class SuporteDetalheView extends StatefulWidget {
  final String chamadoId;
  final SuporteChamadoModel? chamadoInicial;
  final SuporteController? controller;

  const SuporteDetalheView({
    super.key,
    required this.chamadoId,
    this.chamadoInicial,
    this.controller,
  });

  @override
  State<SuporteDetalheView> createState() => _SuporteDetalheViewState();
}

class _SuporteDetalheViewState extends State<SuporteDetalheView> {
  late final SuporteController _controller =
      widget.controller ?? SuporteController();
  final _textoController = TextEditingController();
  final _scrollController = ScrollController();
  final List<AnexoPreparado> _imagens = [];

  SuporteChamadoModel? _chamado;
  bool _carregando = true;
  bool _preparandoImagens = false;
  bool _enviando = false;
  double _progresso = 0;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _chamado = widget.chamadoInicial;
    _carregar();
  }

  @override
  void dispose() {
    _textoController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final detalhe = await _controller.buscarChamado(widget.chamadoId);
      if (!mounted) return;
      setState(() {
        _chamado = detalhe;
        _carregando = false;
      });
      _rolarParaOFim();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = SuporteController.descreverErro(e);
      });
    }
  }

  void _rolarParaOFim() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _mostrarErroSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _selecionarImagens() async {
    if (_enviando || _preparandoImagens) return;
    final vagas = SuporteRepository.maxImagensPorEnvio - _imagens.length;
    if (vagas <= 0) {
      _mostrarErroSnack(
        'Você já atingiu o limite de ${SuporteRepository.maxImagensPorEnvio} imagens nesta mensagem.',
      );
      return;
    }

    setState(() => _preparandoImagens = true);
    try {
      final arquivos = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: AnexoMaterialHelper.extensoesImagem,
      );
      if (arquivos.isEmpty) {
        if (mounted) setState(() => _preparandoImagens = false);
        return;
      }
      if (arquivos.length > vagas) {
        throw FormatException(
          'Você pode anexar no máximo ${SuporteRepository.maxImagensPorEnvio} imagens (restam $vagas).',
        );
      }
      final novas = <AnexoPreparado>[];
      for (final arquivo in arquivos) {
        final bytes = await arquivo.readAsBytes();
        novas.add(
          await _controller.prepararImagem(
            bytes: bytes,
            nomeArquivo: arquivo.name,
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _imagens.addAll(novas);
        _preparandoImagens = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _preparandoImagens = false);
      _mostrarErroSnack(SuporteController.descreverErro(e));
    }
  }

  Future<void> _enviarReplica() async {
    if (_enviando || _preparandoImagens) return;
    final texto = _textoController.text.trim();
    if (texto.isEmpty && _imagens.isEmpty) return;

    setState(() {
      _enviando = true;
      _progresso = 0;
    });

    try {
      await _controller.enviarMensagem(
        chamadoId: widget.chamadoId,
        mensagem: texto,
        imagens: List<AnexoPreparado>.from(_imagens),
        aoProgredir: (p) {
          if (mounted) setState(() => _progresso = p);
        },
      );
      if (!mounted) return;
      _textoController.clear();
      setState(() {
        _imagens.clear();
        _enviando = false;
      });
      await _carregar();
    } catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      _mostrarErroSnack(SuporteController.descreverErro(e));
    }
  }

  Color _corStatus(String status) => switch (status) {
    'respondido' => AppCores.amareloBizzu,
    'resolvido' => Colors.greenAccent,
    _ => const Color(0xFF4FC3F7),
  };

  String _formatarDataHora(DateTime? data) {
    if (data == null) return '';
    final d = data.day.toString().padLeft(2, '0');
    final m = data.month.toString().padLeft(2, '0');
    final h = data.hour.toString().padLeft(2, '0');
    final min = data.minute.toString().padLeft(2, '0');
    return '$d/$m às $h:$min';
  }

  void _abrirGaleriaAnexos(List<SuporteAnexoModel> anexos, int indice) {
    final itens = anexos
        .where((a) => a.url.isNotEmpty)
        .map(
          (a) => ItemImagemGaleria(
            url: a.url,
            subtitulo: [
              if (a.nomeArquivo.isNotEmpty) a.nomeArquivo,
              if (a.tamanhoBytes > 0)
                AnexoMaterialHelper.formatarTamanho(a.tamanhoBytes),
            ].join(' · '),
          ),
        )
        .toList();
    if (itens.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VisualizadorImagemView.galeria(
          titulo: _chamado?.assunto.isNotEmpty == true
              ? _chamado!.assunto
              : 'Anexos do chamado',
          itens: itens,
          indiceInicial: indice,
        ),
      ),
    );
  }

  Widget _construirBalao(SuporteMensagemModel msg) {
    final suporte = msg.isSuporte;
    final anexosComUrl = msg.anexos.where((a) => a.url.isNotEmpty).toList();

    return Align(
      alignment: suporte ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: suporte
              ? const Color(0xFF101820)
              : AppCores.amareloBizzu.withValues(alpha: 0.14),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(suporte ? 4 : 14),
            bottomRight: Radius.circular(suporte ? 14 : 4),
          ),
          border: Border.all(
            color: suporte
                ? Colors.white12
                : AppCores.amareloBizzu.withValues(alpha: 0.45),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (suporte)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppCores.amareloBizzu.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Suporte Bizzu',
                      style: TextStyle(
                        color: AppCores.amareloBizzu,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else
                  const Text(
                    'Você',
                    style: TextStyle(
                      color: AppCores.amareloBizzu,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (msg.criadoEm != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    _formatarDataHora(msg.criadoEm),
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ],
            ),
            if (msg.texto.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                msg.texto,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
            if (anexosComUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(anexosComUrl.length, (i) {
                  final anexo = anexosComUrl[i];
                  return GestureDetector(
                    onTap: () => _abrirGaleriaAnexos(anexosComUrl, i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 96,
                        height: 96,
                        color: const Color(0xFF0A1118),
                        child: Image.network(
                          anexo.url,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppCores.amareloBizzu,
                                ),
                              ),
                            );
                          },
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white38,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chamado = _chamado;
    return Scaffold(
      backgroundColor: const Color(0xFF02080C),
      appBar: AppBar(
        backgroundColor: AppCores.fundoPrimario,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Detalhes do Chamado',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _carregando ? null : _carregar,
            icon: const Icon(Icons.refresh, color: AppCores.amareloBizzu),
            tooltip: 'Atualizar conversa',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (chamado != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFF101820),
                  border: Border(bottom: BorderSide(color: Colors.white12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chamado.assunto.isEmpty ? 'Chamado' : chamado.assunto,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _corStatus(
                              chamado.status,
                            ).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _corStatus(
                                chamado.status,
                              ).withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            chamado.statusLabel,
                            style: TextStyle(
                              color: _corStatus(chamado.status),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            chamado.categoriaLabel,
                            style: const TextStyle(
                              color: Color(0xFFB8C4CE),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _carregando && chamado == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppCores.amareloBizzu,
                      ),
                    )
                  : _erro != null && (chamado?.mensagens.isEmpty ?? true)
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _erro!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppCores.amareloBizzu,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: _carregar,
                              child: const Text(
                                'Tentar novamente',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: AppCores.amareloBizzu,
                      backgroundColor: const Color(0xFF101820),
                      onRefresh: _carregar,
                      child: ListView(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (_erro != null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.redAccent.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              child: Text(
                                _erro!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          if (chamado != null && chamado.mensagens.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                child: Text(
                                  'Nenhuma mensagem ainda.',
                                  style: TextStyle(color: Colors.white54),
                                ),
                              ),
                            )
                          else if (chamado != null)
                            ...chamado.mensagens.map(_construirBalao),
                        ],
                      ),
                    ),
            ),
            if (chamado?.isResolvido == true)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: AppCores.amareloBizzu.withValues(alpha: 0.12),
                child: const Text(
                  'Este chamado está marcado como resolvido. Enviar uma nova mensagem irá reabri-lo.',
                  style: TextStyle(color: AppCores.amareloBizzu, fontSize: 12),
                ),
              ),
            if (_imagens.isNotEmpty || _preparandoImagens || _enviando)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                color: const Color(0xFF101820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_preparandoImagens)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          'Otimizando imagens...',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    if (_imagens.isNotEmpty)
                      SizedBox(
                        height: 68,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _imagens.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) => Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  _imagens[index].bytes,
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: _enviando
                                      ? null
                                      : () => setState(
                                          () => _imagens.removeAt(index),
                                        ),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.72,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_enviando && _imagens.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: _progresso > 0 ? _progresso : null,
                        minHeight: 4,
                        color: AppCores.amareloBizzu,
                        backgroundColor: Colors.white12,
                      ),
                    ],
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              decoration: const BoxDecoration(
                color: Color(0xFF101820),
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: _enviando || _preparandoImagens
                        ? null
                        : _selecionarImagens,
                    icon: Icon(
                      Icons.attach_file,
                      color:
                          _imagens.length < SuporteRepository.maxImagensPorEnvio
                          ? AppCores.amareloBizzu
                          : Colors.white38,
                    ),
                    tooltip:
                        'Anexar imagens (${_imagens.length}/${SuporteRepository.maxImagensPorEnvio})',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textoController,
                      enabled: !_enviando,
                      maxLength: SuporteController.maxCaracteresMensagem,
                      minLines: 1,
                      maxLines: 4,
                      style: const TextStyle(color: Colors.white),
                      cursorColor: AppCores.amareloBizzu,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Escreva sua resposta...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: const Color(0xFF0A1118),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: _enviando || _preparandoImagens
                        ? null
                        : _enviarReplica,
                    style: IconButton.styleFrom(
                      backgroundColor: AppCores.amareloBizzu,
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: AppCores.amareloBizzu.withValues(
                        alpha: 0.35,
                      ),
                    ),
                    icon: _enviando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    tooltip: 'Enviar',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
