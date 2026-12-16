import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/widgets/atalho_material.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

typedef SelecionadorArquivoAnexo =
    Future<({String nome, Uint8List bytes})?> Function();

typedef SelecionadorArquivosAnexo =
    Future<List<({String nome, Uint8List bytes})>> Function({
      required bool somenteImagens,
    });

class NovoMaterialBottomSheet extends StatefulWidget {
  final MaterialEstudoController controller;
  final SelecionadorArquivoAnexo? selecionarArquivo;
  final SelecionadorArquivosAnexo? selecionarArquivos;

  const NovoMaterialBottomSheet({
    super.key,
    required this.controller,
    this.selecionarArquivo,
    this.selecionarArquivos,
  });

  @override
  State<NovoMaterialBottomSheet> createState() =>
      _NovoMaterialBottomSheetState();
}

class _NovoMaterialBottomSheetState extends State<NovoMaterialBottomSheet> {
  static const _tiposLink = {
    'video': 'Vídeo',
    'pdf': 'PDF',
    'site': 'Curso / Site',
    'outro': 'Outro',
  };
  late final TextEditingController _titulo;
  late final TextEditingController _url;
  late final FocusNode _tituloFocus;
  late final FocusNode _urlFocus;
  List<ConcursoModel> _concursos = [];
  List<String> _assuntos = [];
  String? _concursoId;
  String? _materia;
  String _assunto = '';
  String _origem = MaterialEstudoModel.origemLink;
  String _tipo = 'video';
  final List<AnexoPreparado> _anexosPreparados = [];
  bool _preparandoAnexo = false;
  double _progressoUpload = 0;
  String? _erro;
  String? _erroConcursos;
  String? _erroAssuntos;
  bool _carregandoConcursos = true;
  bool _carregandoAssuntos = false;
  bool _salvando = false;
  int _consultaAssuntos = 0;

  bool get _modoAnexo => _origem == MaterialEstudoModel.origemAnexo;
  bool get _apenasImagensSelecionadas =>
      _anexosPreparados.isNotEmpty &&
      _anexosPreparados.every((a) => a.tipo == 'imagem');

  @override
  void initState() {
    super.initState();
    _titulo = TextEditingController();
    _url = TextEditingController();
    _tituloFocus = FocusNode();
    _urlFocus = FocusNode();
    _carregarConcursos();
  }

  Future<void> _carregarConcursos() async {
    setState(() {
      _carregandoConcursos = true;
      _erroConcursos = null;
    });
    try {
      final concursos = await widget.controller.buscarConcursosUsuario();
      if (!mounted) return;
      setState(() {
        _concursos = concursos;
        _concursoId = concursos.length == 1 ? concursos.single.id : null;
        _materia = null;
        _assunto = '';
        _assuntos = [];
        _carregandoConcursos = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoConcursos = false;
        _erroConcursos = 'Não foi possível carregar seus concursos.';
      });
    }
  }

  ConcursoModel? get _concursoSelecionado {
    for (final concurso in _concursos) {
      if (concurso.id == _concursoId) return concurso;
    }
    return null;
  }

  void _selecionarConcurso(String? concursoId) {
    _consultaAssuntos++;
    setState(() {
      _concursoId = concursoId;
      _materia = null;
      _assunto = '';
      _assuntos = [];
      _carregandoAssuntos = false;
      _erroAssuntos = null;
      _erro = null;
    });
  }

  Future<void> _selecionarMateria(String? materia) async {
    final concursoId = _concursoId;
    final consultaAtual = ++_consultaAssuntos;
    setState(() {
      _materia = materia;
      _assunto = '';
      _assuntos = [];
      _carregandoAssuntos = materia != null && concursoId != null;
      _erroAssuntos = null;
      _erro = null;
    });
    if (materia == null || concursoId == null) return;

    try {
      final assuntos = await widget.controller.buscarAssuntosDaMateria(
        concursoId,
        materia,
      );
      if (!mounted || consultaAtual != _consultaAssuntos) return;
      setState(() {
        _assuntos = assuntos;
        _carregandoAssuntos = false;
      });
    } catch (_) {
      if (!mounted || consultaAtual != _consultaAssuntos) return;
      setState(() {
        _carregandoAssuntos = false;
        _erroAssuntos = 'Não foi possível carregar os assuntos.';
      });
    }
  }

  Future<void> _escolherArquivos({bool adicionarImagens = false}) async {
    if (_salvando || _preparandoAnexo) return;
    setState(() {
      _preparandoAnexo = true;
      _erro = null;
    });

    try {
      final brutos = <({String nome, Uint8List bytes})>[];

      if (widget.selecionarArquivos != null) {
        brutos.addAll(
          await widget.selecionarArquivos!(somenteImagens: adicionarImagens),
        );
      } else if (widget.selecionarArquivo != null) {
        final selecionado = await widget.selecionarArquivo!();
        if (selecionado != null) brutos.add(selecionado);
      } else {
        final arquivos = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: adicionarImagens
              ? AnexoMaterialHelper.extensoesImagem
              : AnexoMaterialHelper.extensoesPermitidas,
        );
        for (final arquivo in arquivos) {
          final info = AnexoMaterialHelper.validarExtensao(arquivo.name);
          final tamanhoBruto = await arquivo.length();
          if (!info.isImagem && tamanhoBruto != null) {
            AnexoMaterialHelper.validarTamanhoArquivo(tamanhoBruto);
          }
          final bytes = await arquivo.readAsBytes();
          brutos.add((nome: arquivo.name, bytes: bytes));
        }
      }

      if (brutos.isEmpty) {
        if (mounted) setState(() => _preparandoAnexo = false);
        return;
      }

      final novosPreparados = <AnexoPreparado>[];
      for (final item in brutos) {
        final preparado = await widget.controller.prepararAnexo(
          bytes: item.bytes,
          nomeArquivo: item.nome,
        );
        novosPreparados.add(preparado);
      }

      final temNaoImagem = novosPreparados.any((a) => a.tipo != 'imagem');
      if (adicionarImagens && temNaoImagem) {
        throw const FormatException(
          'Selecione apenas imagens (JPG, PNG ou WEBP) para adicionar à galeria.',
        );
      }
      if (!adicionarImagens && novosPreparados.length > 1 && temNaoImagem) {
        throw const FormatException(
          'Apenas imagens podem ser agrupadas no mesmo material. Para PDF ou ZIP, selecione 1 arquivo por vez.',
        );
      }

      final listaResultante = adicionarImagens
          ? [..._anexosPreparados, ...novosPreparados]
          : novosPreparados;

      final totalBytes = listaResultante.fold<int>(
        0,
        (soma, item) => soma + item.tamanhoBytes,
      );
      final limitePlano = PlanoController.instance.temUsuario
          ? PlanoController.instance.limiteAnexosMaterial
          : widget.controller.cotaAnexos.maxAnexos;
      if (limitePlano != -1 && listaResultante.length > limitePlano) {
        if (mounted) {
          setState(() => _preparandoAnexo = false);
          await UpgradeProBottomSheet.exibir(context,
            tituloRecurso: 'Limite de anexos',
            descricaoBloqueio: 'Seu plano permite até $limitePlano anexo(s) por material.');
        }
        return;
      }
      if (totalBytes > widget.controller.cotaAnexos.maxBytesTotais) {
        throw FormatException(
          'Os arquivos selecionados somam ${AnexoMaterialHelper.formatarTamanho(totalBytes)} '
          'e excedem o limite total de ${AnexoMaterialHelper.formatarTamanho(widget.controller.cotaAnexos.maxBytesTotais)}.',
        );
      }

      if (!mounted) return;
      setState(() {
        _anexosPreparados
          ..clear()
          ..addAll(listaResultante);
        _preparandoAnexo = false;
        _erro = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _preparandoAnexo = false;
        _erro = MaterialEstudoController.descreverErro(e);
      });
    }
  }

  @override
  void dispose() {
    _tituloFocus.dispose();
    _urlFocus.dispose();
    _titulo.dispose();
    _url.dispose();
    super.dispose();
  }

  void _fechar(bool salvo) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(salvo);
  }

  Future<void> _salvar() async {
    if (_salvando || _preparandoAnexo) return;
    final plano = PlanoController.instance;
    if (plano.temUsuario && (!plano.podeUsar('materiaisEstudo') ||
        (_modoAnexo && plano.limiteAnexosMaterial != -1 &&
          _anexosPreparados.length > plano.limiteAnexosMaterial))) {
      await UpgradeProBottomSheet.exibir(context,
        tituloRecurso: 'Meus Materiais',
        descricaoBloqueio: 'Este envio excede os recursos ou limites do seu plano atual.');
      return;
    }
    if (_concursoId == null || _materia == null) {
      setState(() => _erro = 'Selecione um concurso e uma matéria.');
      return;
    }
    if (_modoAnexo && _anexosPreparados.isEmpty) {
      setState(() => _erro = 'Selecione um arquivo (PDF, imagem ou ZIP).');
      return;
    }

    setState(() {
      _salvando = true;
      _progressoUpload = 0;
      _erro = null;
    });

    try {
      if (_modoAnexo) {
        if (_anexosPreparados.length == 1) {
          await widget.controller.salvarAnexo(
            concursoId: _concursoId,
            materia: _materia!,
            assunto: _assunto,
            titulo: _titulo.text,
            anexo: _anexosPreparados.first,
            aoProgredir: (progresso) {
              if (!mounted) return;
              setState(() => _progressoUpload = progresso);
            },
          );
        } else {
          await widget.controller.salvarAnexos(
            concursoId: _concursoId,
            materia: _materia!,
            assunto: _assunto,
            titulo: _titulo.text,
            anexos: List<AnexoPreparado>.from(_anexosPreparados),
            aoProgredir: (progresso) {
              if (!mounted) return;
              setState(() => _progressoUpload = progresso);
            },
          );
        }
      } else {
        await widget.controller.salvarMaterial(
          concursoId: _concursoId,
          materia: _materia!,
          assunto: _assunto,
          titulo: _titulo.text,
          url: _url.text,
          tipo: _tipo,
        );
      }
      if (!mounted) return;
      _fechar(true);
    } on FormatException catch (erro) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = erro.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = _modoAnexo
            ? MaterialEstudoController.descreverErro(e)
            : 'Não foi possível salvar o material.';
      });
    }
  }

  Widget _seletorOrigem() {
    Widget botao({
      required String valor,
      required IconData icone,
      required String rotulo,
    }) {
      final selecionado = _origem == valor;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _salvando || _preparandoAnexo
              ? null
              : () => setState(() {
                  _origem = valor;
                  _erro = null;
                }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: selecionado ? AppCores.amareloBizzu : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icone,
                  size: 18,
                  color: selecionado ? Colors.black : Colors.white70,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    rotulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selecionado ? Colors.black : Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1118),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          botao(
            valor: MaterialEstudoModel.origemLink,
            icone: Icons.link,
            rotulo: 'Link',
          ),
          const SizedBox(width: 4),
          botao(
            valor: MaterialEstudoModel.origemAnexo,
            icone: Icons.attach_file,
            rotulo: 'Anexo (PDF, Imagem ou ZIP)',
          ),
        ],
      ),
    );
  }

  Widget _secaoAnexo() {
    final totalBytes = _anexosPreparados.fold<int>(
      0,
      (soma, item) => soma + item.tamanhoBytes,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        if (_preparandoAnexo)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1B232E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppCores.amareloBizzu,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Preparando e otimizando arquivo(s)...',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          )
        else if (_anexosPreparados.isEmpty)
          OutlinedButton.icon(
            key: const ValueKey('escolher-anexo-material'),
            onPressed: _salvando ? null : () => _escolherArquivos(),
            icon: const Icon(Icons.upload_file, color: AppCores.amareloBizzu),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Escolher arquivo do celular',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'PDF, ZIP ou várias imagens (JPG, PNG, WEBP) • Máx. 5 MB/arquivo',
                    style: TextStyle(color: Color(0xFFB8C4CE), fontSize: 12),
                  ),
                ],
              ),
            ),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              backgroundColor: const Color(0xFF16202A),
              side: const BorderSide(color: AppCores.amareloBizzu, width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        else if (_apenasImagensSelecionadas) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF16202A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppCores.amareloBizzu, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      color: corBadgeTipoMaterial('imagem'),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _anexosPreparados.length == 1
                            ? '1 imagem · ${AnexoMaterialHelper.formatarTamanho(totalBytes)}'
                            : '${_anexosPreparados.length} imagens · ${AnexoMaterialHelper.formatarTamanho(totalBytes)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _salvando ? null : () => _escolherArquivos(),
                      child: const Text(
                        'Trocar',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 86,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _anexosPreparados.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final imgItem = _anexosPreparados[index];
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 86,
                              height: 86,
                              color: const Color(0xFF0A1118),
                              child: Image.memory(
                                imgItem.bytes,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Center(
                                  child: Icon(
                                    Icons.image_outlined,
                                    color: Colors.white54,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: InkWell(
                              onTap: _salvando
                                  ? null
                                  : () => setState(
                                      () => _anexosPreparados.removeAt(index),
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
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('adicionar-mais-imagens-material'),
                  onPressed: _salvando
                      ? null
                      : () => _escolherArquivos(adicionarImagens: true),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    color: AppCores.amareloBizzu,
                    size: 18,
                  ),
                  label: const Text(
                    'Adicionar mais imagens',
                    style: TextStyle(
                      color: AppCores.amareloBizzu,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: AppCores.amareloBizzu.withValues(alpha: 0.6),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF16202A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppCores.amareloBizzu, width: 1.2),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: corBadgeTipoMaterial(
                      _anexosPreparados.first.tipo,
                    ).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    iconeTipoMaterial(_anexosPreparados.first.tipo),
                    color: corBadgeTipoMaterial(_anexosPreparados.first.tipo),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _anexosPreparados.first.nomeArquivo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: corBadgeTipoMaterial(
                                _anexosPreparados.first.tipo,
                              ).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              rotuloTipoMaterial(_anexosPreparados.first.tipo),
                              style: TextStyle(
                                color: corBadgeTipoMaterial(
                                  _anexosPreparados.first.tipo,
                                ),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            AnexoMaterialHelper.formatarTamanho(
                              _anexosPreparados.first.tamanhoBytes,
                            ),
                            style: const TextStyle(
                              color: Color(0xFFB8C4CE),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _salvando ? null : () => _escolherArquivos(),
                  icon: const Icon(Icons.swap_horiz, color: Colors.white70),
                  tooltip: 'Trocar arquivo',
                ),
              ],
            ),
          ),
        ],
        if (_salvando) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _progressoUpload > 0 ? _progressoUpload : null,
              minHeight: 6,
              color: AppCores.amareloBizzu,
              backgroundColor: Colors.white12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _progressoUpload > 0
                ? 'Enviando anexo(s)... ${(_progressoUpload * 100).round()}%'
                : 'Iniciando envio...',
            style: const TextStyle(color: Color(0xFFB8C4CE), fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _campo(
    TextEditingController controller,
    FocusNode focus,
    String nome, {
    String? dica,
    TextInputType? teclado,
  }) => TextField(
    controller: controller,
    focusNode: focus,
    keyboardType: teclado,
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      labelText: nome,
      hintText: dica,
      labelStyle: const TextStyle(color: Colors.white70),
      hintStyle: const TextStyle(color: Colors.white38),
      enabledBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white24),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppCores.amareloBizzu),
      ),
    ),
  );

  Widget _seletor({
    required Key key,
    required String rotulo,
    required String? valor,
    required List<(String, String)> opcoes,
    required ValueChanged<String?>? aoMudar,
  }) => DropdownButtonFormField<String>(
    key: key,
    initialValue: valor,
    isExpanded: true,
    itemHeight: null,
    dropdownColor: const Color(0xFF1B232E),
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      labelText: rotulo,
      labelStyle: const TextStyle(color: Colors.white70),
      enabledBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white24),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppCores.amareloBizzu),
      ),
    ),
    items: opcoes
        .map(
          (opcao) => DropdownMenuItem<String>(
            value: opcao.$1,
            child: Text(opcao.$2, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    selectedItemBuilder: (context) => opcoes
        .map(
          (opcao) => Align(
            alignment: Alignment.centerLeft,
            child: Text(opcao.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: aoMudar,
  );

  @override
  Widget build(BuildContext context) {
    final concurso = _concursoSelecionado;
    final materias = concurso == null
        ? <String>[]
        : MaterialEstudoController.extrairMateriasDoConcurso(concurso);
    final podeSalvar =
        !_salvando &&
        !_preparandoAnexo &&
        !_carregandoConcursos &&
        _concursos.isNotEmpty &&
        _concursoId != null &&
        _materia != null &&
        !_carregandoAssuntos &&
        (!_modoAnexo || _anexosPreparados.isNotEmpty);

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
                      'Novo material',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _salvando ? null : () => _fechar(false),
                    icon: const Icon(Icons.close, color: Colors.white70),
                    tooltip: 'Fechar',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _seletorOrigem(),
              const SizedBox(height: 12),
              if (_carregandoConcursos)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                )
              else if (_erroConcursos != null) ...[
                Text(
                  _erroConcursos!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
                TextButton(
                  onPressed: _carregarConcursos,
                  child: const Text('Tentar novamente'),
                ),
              ] else if (_concursos.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Cadastre um concurso primeiro para vincular materiais às matérias do edital.',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              else ...[
                _seletor(
                  key: const ValueKey('concurso-material'),
                  rotulo: 'Concurso',
                  valor: _concursoId,
                  opcoes: _concursos
                      .where((item) => item.id != null)
                      .map(
                        (item) => (
                          item.id!,
                          item.cargo.trim().isEmpty
                              ? item.nome
                              : '${item.nome} - ${item.cargo}',
                        ),
                      )
                      .toList(),
                  aoMudar: _salvando ? null : _selecionarConcurso,
                ),
                const SizedBox(height: 8),
                _seletor(
                  key: ValueKey('materia-$_concursoId'),
                  rotulo: 'Matéria',
                  valor: _materia,
                  opcoes: materias.map((nome) => (nome, nome)).toList(),
                  aoMudar: _salvando || concurso == null || materias.isEmpty
                      ? null
                      : _selecionarMateria,
                ),
                if (concurso != null && materias.isEmpty)
                  const Text(
                    'Este concurso ainda não tem matérias cadastradas.',
                    style: TextStyle(color: Colors.white70),
                  ),
                const SizedBox(height: 8),
                _seletor(
                  key: ValueKey('assunto-$_concursoId-$_materia'),
                  rotulo: 'Assunto (opcional)',
                  valor: _assunto,
                  opcoes: [
                    ('', 'Geral / Sem assunto específico'),
                    ..._assuntos.map((nome) => (nome, nome)),
                  ],
                  aoMudar: _salvando || _materia == null || _carregandoAssuntos
                      ? null
                      : (valor) => setState(() => _assunto = valor ?? ''),
                ),
                if (_carregandoAssuntos)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                if (_erroAssuntos != null) ...[
                  Text(
                    _erroAssuntos!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  TextButton(
                    onPressed: () => _selecionarMateria(_materia),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ],
              _campo(
                _titulo,
                _tituloFocus,
                'Título (opcional)',
                dica: _modoAnexo
                    ? 'Se vazio, usa o nome do arquivo'
                    : null,
              ),
              if (_modoAnexo)
                _secaoAnexo()
              else ...[
                _campo(
                  _url,
                  _urlFocus,
                  'Link (URL)',
                  dica: 'https://...',
                  teclado: TextInputType.url,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _tiposLink.entries
                      .map(
                        (item) => ChoiceChip(
                          label: Text(
                            item.value,
                            style: TextStyle(
                              color: _tipo == item.key
                                  ? Colors.black
                                  : Colors.white70,
                            ),
                          ),
                          selected: _tipo == item.key,
                          selectedColor: AppCores.amareloBizzu,
                          backgroundColor: const Color(0xFF1B232E),
                          side: BorderSide(
                            color: _tipo == item.key
                                ? AppCores.amareloBizzu
                                : Colors.white24,
                          ),
                          onSelected: (_) => setState(() => _tipo = item.key),
                        ),
                      )
                      .toList(),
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
                ),
                onPressed: podeSalvar ? _salvar : null,
                child: Text(
                  _salvando
                      ? (_modoAnexo ? 'Enviando...' : 'Salvando...')
                      : (_modoAnexo ? 'Salvar anexo' : 'Salvar link'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
