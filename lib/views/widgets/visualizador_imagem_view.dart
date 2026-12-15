import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/theme/appCores.dart';

class VisualizadorImagemView extends StatefulWidget {
  final String titulo;
  final File arquivo;
  final String? subtitulo;

  const VisualizadorImagemView({
    super.key,
    required this.titulo,
    required this.arquivo,
    this.subtitulo,
  });

  @override
  State<VisualizadorImagemView> createState() => _VisualizadorImagemViewState();
}

class _VisualizadorImagemViewState extends State<VisualizadorImagemView> {
  final TransformationController _transformController =
      TransformationController();

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _resetarZoom() {
    _transformController.value = Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) {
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
            if (widget.subtitulo != null && widget.subtitulo!.isNotEmpty)
              Text(
                widget.subtitulo!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFB8C4CE),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _resetarZoom,
            icon: const Icon(Icons.fit_screen, color: AppCores.amareloBizzu),
            tooltip: 'Ajustar zoom',
          ),
        ],
      ),
      body: SafeArea(
        child: InteractiveViewer(
          transformationController: _transformController,
          minScale: 0.5,
          maxScale: 5.0,
          child: Center(
            child: Image.file(
              widget.arquivo,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white54,
                      size: 48,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Não foi possível exibir esta imagem.',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
