import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/suporte_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/repositories/suporte_repository.dart';
import 'package:bizzu_concursos/models/suporte_chamado_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';

class NovoChamadoBottomSheet extends StatefulWidget {
  final SuporteController controller;

  const NovoChamadoBottomSheet({super.key, required this.controller});

  @override
  State<NovoChamadoBottomSheet> createState() => _NovoChamadoBottomSheetState();
}

class _NovoChamadoBottomSheetState extends State<NovoChamadoBottomSheet> {
  final _assuntoController = TextEditingController();
  final _mensagemController = TextEditingController();
  final List<AnexoPreparado> _imagens = [];
  String _categoria = 'duvida';
  bool _preparandoImagens = false;
  bool _enviando = false;
  double _progresso = 0;
  String? _erro;

  @override
  void dispose() {
    _assuntoController.dispose();
    _mensagemController.dispose();
    super.dispose();
  }

  Future<void> _selecionarImagens() async {
    if (_enviando || _preparandoImagens) return;
    final vagasRestantes =
        SuporteRepository.maxImagensPorEnvio - _imagens.length;
    if (vagasRestantes <= 0) {
      setState(
        () => _erro =
            'Limite de ${SuporteRepository.maxImagensPorEnvio} imagens atingido.',
      );
      return;
    }

    setState(() {
      _preparandoImagens = true;
      _erro = null;
    });

    try {
      final arquivos = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: AnexoMaterialHelper.extensoesImagem,
      );
      if (arquivos.isEmpty) {
        if (mounted) setState(() => _preparandoImagens = false);
        return;
      }

      if (arquivos.length > vagasRestantes) {
        throw FormatException(
          'Você pode anexar no máximo ${SuporteRepository.maxImagensPorEnvio} imagens por chamado (restam $vagasRestantes).',
        );
      }

      final novas = <AnexoPreparado>[];
      for (final arquivo in arquivos) {
        final bytes = await arquivo.readAsBytes();
        final preparada = await widget.controller.prepararImagem(
          bytes: bytes,
          nomeArquivo: arquivo.name,
        );
        novas.add(preparada);
      }

      if (!mounted) return;
      setState(() {
        _imagens.addAll(novas);
        _preparandoImagens = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _preparandoImagens = false;
        _erro = SuporteController.descreverErro(e);
      });
    }
  }

  Future<void> _enviar() async {
    if (_enviando || _preparandoImagens) return;
    setState(() {
      _enviando = true;
      _progresso = 0;
      _erro = null;
    });

    try {
      final chamado = await widget.controller.abrirChamado(
        categoria: _categoria,
        assunto: _assuntoController.text,
        mensagem: _mensagemController.text,
        imagens: List<AnexoPreparado>.from(_imagens),
        aoProgredir: (p) {
          if (mounted) setState(() => _progresso = p);
        },
      );
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(chamado);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _erro = SuporteController.descreverErro(e);
      });
    }
  }

  InputDecoration _decoracao(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: Color(0xFFB8C4CE)),
    floatingLabelStyle: const TextStyle(color: AppCores.amareloBizzu),
    hintStyle: const TextStyle(color: Colors.white38),
    filled: true,
    fillColor: const Color(0xFF0A1118),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Colors.white12),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppCores.amareloBizzu, width: 1.5),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final podeAdicionarMais =
        _imagens.length < SuporteRepository.maxImagensPorEnvio;

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.viewPaddingOf(context).bottom +
              16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Novo chamado',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _enviando ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white70),
                    tooltip: 'Fechar',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Categoria',
                style: TextStyle(
                  color: Color(0xFFB8C4CE),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: SuporteChamadoModel.rotulosCategoria.entries.map((e) {
                  final selecionada = _categoria == e.key;
                  return ChoiceChip(
                    label: Text(
                      e.value,
                      style: TextStyle(
                        color: selecionada ? Colors.black : Colors.white70,
                        fontWeight: selecionada
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    selected: selecionada,
                    selectedColor: AppCores.amareloBizzu,
                    backgroundColor: const Color(0xFF0A1118),
                    side: BorderSide(
                      color: selecionada
                          ? AppCores.amareloBizzu
                          : Colors.white24,
                    ),
                    onSelected: _enviando
                        ? null
                        : (_) => setState(() => _categoria = e.key),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _assuntoController,
                enabled: !_enviando,
                style: const TextStyle(color: Colors.white),
                cursorColor: AppCores.amareloBizzu,
                textCapitalization: TextCapitalization.sentences,
                decoration: _decoracao(
                  'Assunto',
                  hint: 'Ex.: Erro ao importar edital em PDF',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _mensagemController,
                enabled: !_enviando,
                maxLength: SuporteController.maxCaracteresMensagem,
                style: const TextStyle(color: Colors.white),
                cursorColor: AppCores.amareloBizzu,
                maxLines: 4,
                minLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: _decoracao(
                  'Mensagem',
                  hint: 'Explique o que aconteceu ou como podemos ajudar...',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Prints / imagens (${_imagens.length}/${SuporteRepository.maxImagensPorEnvio})',
                    style: const TextStyle(
                      color: Color(0xFFB8C4CE),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (podeAdicionarMais)
                    TextButton.icon(
                      onPressed: _enviando || _preparandoImagens
                          ? null
                          : _selecionarImagens,
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: AppCores.amareloBizzu,
                        size: 18,
                      ),
                      label: Text(
                        _imagens.isEmpty ? 'Anexar imagens' : 'Adicionar mais',
                        style: const TextStyle(
                          color: AppCores.amareloBizzu,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              if (_preparandoImagens)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppCores.amareloBizzu,
                        ),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Otimizando imagens...',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              if (_imagens.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _imagens.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final img = _imagens[index];
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 84,
                              height: 84,
                              color: const Color(0xFF0A1118),
                              child: Image.memory(
                                img.bytes,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Icon(
                                  Icons.image_outlined,
                                  color: Colors.white54,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: InkWell(
                              onTap: _enviando
                                  ? null
                                  : () => setState(
                                      () => _imagens.removeAt(index),
                                    ),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
              if (_enviando && _imagens.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _progresso > 0 ? _progresso : null,
                    minHeight: 6,
                    color: AppCores.amareloBizzu,
                    backgroundColor: Colors.white12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _progresso > 0
                      ? 'Enviando imagens... ${(_progresso * 100).round()}%'
                      : 'Enviando chamado...',
                  style: const TextStyle(
                    color: Color(0xFFB8C4CE),
                    fontSize: 12,
                  ),
                ),
              ],
              if (_erro != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    _erro!,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppCores.amareloBizzu,
                  foregroundColor: Colors.black,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _enviando || _preparandoImagens ? null : _enviar,
                child: Text(
                  _enviando ? 'Enviando...' : 'Enviar chamado',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
