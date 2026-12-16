import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/theme/appCores.dart';

class ItemImagemGaleria {
  final File? arquivo;
  final String? url;
  final String? subtitulo;

  const ItemImagemGaleria({this.arquivo, this.url, this.subtitulo})
    : assert(arquivo != null || url != null);
}

class VisualizadorImagemView extends StatefulWidget {
  final String titulo;
  final List<ItemImagemGaleria> itens;
  final int indiceInicial;

  VisualizadorImagemView({
    super.key,
    required this.titulo,
    required File arquivo,
    String? subtitulo,
  }) : itens = [ItemImagemGaleria(arquivo: arquivo, subtitulo: subtitulo)],
       indiceInicial = 0;

  const VisualizadorImagemView.galeria({
    super.key,
    required this.titulo,
    required this.itens,
    this.indiceInicial = 0,
  });

  @override
  State<VisualizadorImagemView> createState() => _VisualizadorImagemViewState();
}

class _VisualizadorImagemViewState extends State<VisualizadorImagemView> {
  late final PageController _pageController;
  final Map<int, TransformationController> _controllers = {};
  late int _indiceAtual;

  @override
  void initState() {
    super.initState();
    _indiceAtual = widget.itens.isEmpty
        ? 0
        : widget.indiceInicial.clamp(0, widget.itens.length - 1);
    _pageController = PageController(initialPage: _indiceAtual);
  }

  TransformationController _controllerDaPagina(int indice) =>
      _controllers.putIfAbsent(indice, TransformationController.new);

  @override
  void dispose() {
    _pageController.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _resetarZoom() {
    _controllerDaPagina(_indiceAtual).value = Matrix4.identity();
  }

  Widget _erroImagem() => const Padding(
    padding: EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
        SizedBox(height: 12),
        Text(
          'Não foi possível exibir esta imagem.',
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
      ],
    ),
  );

  Widget _construirImagem(ItemImagemGaleria item) {
    if (item.arquivo != null) {
      return Image.file(
        item.arquivo!,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _erroImagem(),
      );
    }
    return Image.network(
      item.url!,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        final total = progress.expectedTotalBytes;
        final valor = total != null && total > 0
            ? progress.cumulativeBytesLoaded / total
            : null;
        return Center(
          child: CircularProgressIndicator(
            value: valor,
            color: AppCores.amareloBizzu,
          ),
        );
      },
      errorBuilder: (_, _, _) => _erroImagem(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.itens.length;
    final subtituloAtual = total > 0 ? widget.itens[_indiceAtual].subtitulo : null;

    return Scaffold(
      backgroundColor: const Color(0xFF02080C),
      appBar: AppBar(
        backgroundColor: AppCores.fundoPrimario,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (subtituloAtual != null && subtituloAtual.isNotEmpty)
              Text(
                subtituloAtual,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFB8C4CE), fontSize: 12),
              ),
          ],
        ),
        actions: [
          if (total > 1)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_indiceAtual + 1} / $total',
                  style: const TextStyle(
                    color: AppCores.amareloBizzu,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: _resetarZoom,
            icon: const Icon(Icons.fit_screen, color: AppCores.amareloBizzu),
            tooltip: 'Ajustar zoom',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: total == 0
            ? Center(child: _erroImagem())
            : PageView.builder(
                controller: _pageController,
                itemCount: total,
                onPageChanged: (indice) => setState(() => _indiceAtual = indice),
                itemBuilder: (context, indice) => InteractiveViewer(
                  transformationController: _controllerDaPagina(indice),
                  minScale: 0.5,
                  maxScale: 5.0,
                  child: Center(child: _construirImagem(widget.itens[indice])),
                ),
              ),
      ),
    );
  }
}
