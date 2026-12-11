import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';

class NovoMaterialBottomSheet extends StatefulWidget {
  final MaterialEstudoController controller;

  const NovoMaterialBottomSheet({super.key, required this.controller});

  @override
  State<NovoMaterialBottomSheet> createState() =>
      _NovoMaterialBottomSheetState();
}

class _NovoMaterialBottomSheetState extends State<NovoMaterialBottomSheet> {
  static const _tipos = {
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
  String _tipo = 'video';
  String? _erro;
  String? _erroConcursos;
  String? _erroAssuntos;
  bool _carregandoConcursos = true;
  bool _carregandoAssuntos = false;
  bool _salvando = false;
  int _consultaAssuntos = 0;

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
    if (_salvando) return;
    if (_concursoId == null || _materia == null) {
      setState(() => _erro = 'Selecione um concurso e uma matéria.');
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      await widget.controller.salvarMaterial(
        concursoId: _concursoId,
        materia: _materia!,
        assunto: _assunto,
        titulo: _titulo.text,
        url: _url.text,
        tipo: _tipo,
      );
      if (!mounted) return;
      _fechar(true);
    } on FormatException catch (erro) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = erro.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = 'Não foi possível salvar o material.';
      });
    }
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
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 16,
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
              _campo(_titulo, _tituloFocus, 'Título (opcional)'),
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
                children: _tipos.entries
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
              if (_erro != null) ...[
                const SizedBox(height: 12),
                Text(_erro!, style: const TextStyle(color: Colors.redAccent)),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppCores.amareloBizzu,
                  foregroundColor: Colors.black,
                ),
                onPressed:
                    _salvando ||
                        _carregandoConcursos ||
                        _concursos.isEmpty ||
                        _concursoId == null ||
                        _materia == null ||
                        _carregandoAssuntos
                    ? null
                    : _salvar,
                child: Text(
                  _salvando ? 'Salvando...' : 'Salvar link',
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
