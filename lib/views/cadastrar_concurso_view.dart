import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:bizzu_concursos/controllers/cadastro_concurso_controller.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/views/widgets/campo_texto_customizado.dart';
import 'package:bizzu_concursos/views/widgets/botao_customizado.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/cadastro_concurso_ia_view.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/models/repositories/concurso_repository.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class CadastrarConcursoView extends StatefulWidget {
  final ConcursoModel? concursoParaEditar;

  const CadastrarConcursoView({super.key, this.concursoParaEditar});

  @override
  State<CadastrarConcursoView> createState() => _CadastrarConcursoViewState();
}

class _CadastrarConcursoViewState extends State<CadastrarConcursoView> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _dataController = TextEditingController();
  final _cargoController = TextEditingController();

  final _novaMateriaController = TextEditingController();

  final _controller = CadastroConcursoController();

  List<String> _todasAsMaterias = [];
  List<String> _materiasSelecionadas = [];
  List<Map<String, dynamic>> _materiasComAssuntosDaAPI = [];

  bool _estaCarregando = false;
  bool _carregandoMateriasGerais = true;

  @override
  void initState() {
    super.initState();
    _carregarMateriasIniciais();

    if (widget.concursoParaEditar != null) {
      _nomeController.text = widget.concursoParaEditar!.nome;
      _dataController.text = widget.concursoParaEditar!.dataProva;
      _cargoController.text = widget.concursoParaEditar!.cargo;

      _materiasSelecionadas = _controller.processarMateriasSalvas(
        widget.concursoParaEditar!.materias,
      );
    }
  }

  Future<void> _carregarMateriasIniciais() async {
    List<String> materiasDaApi = [];
    String? erro;
    try {
      materiasDaApi = await _controller.buscarMateriasDaApi();
    } catch (e, st) {
      debugPrint('Erro ao carregar matérias: $e\n$st');
      erro = _controller.descreverErro(e);
    }

    if (!mounted) return;
    setState(() {
      _todasAsMaterias = [
        ..._todasAsMaterias,
        ...materiasDaApi.where((m) => !_todasAsMaterias.contains(m)),
      ];
      _carregandoMateriasGerais = false;
    });

    if (erro != null) {
      _mostrarErro('Não foi possível carregar as matérias. $erro');
    }
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 6),
      ),
    );
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _dataController.dispose();
    _cargoController.dispose();
    _novaMateriaController.dispose();
    super.dispose();
  }

  Future<void> _selecionarData(BuildContext context) async {
    final dataSelecionada = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppCores.amareloBizzu,
              onPrimary: Colors.black,
              surface: Color(0xFF101820),
              onSurface: Colors.white,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: Color(0xFF02080C),
            ),
          ),
          child: child!,
        );
      },
    );

    if (dataSelecionada != null) {
      setState(() {
        _dataController.text = _controller.formatarDataParaExibicao(
          dataSelecionada,
        );
      });
    }
  }

  Future<void> _abrirMenuDeImportacao() async {
    if (!PlanoController.instance.podeUsar('importarCatalogoEditais')) {
      await UpgradeProBottomSheet.exibir(context,
        tituloRecurso: 'Catálogo oficial',
        descricaoBloqueio: 'A importação do catálogo não está incluída no seu plano atual.');
      return;
    }
    setState(() => _estaCarregando = true);

    List<Map<String, String>> editaisDisponiveis;
    try {
      editaisDisponiveis = await _controller.buscarListaDeEditais();
    } catch (e, st) {
      debugPrint('Erro ao buscar editais: $e\n$st');
      if (!mounted) return;
      setState(() => _estaCarregando = false);
      _mostrarErro(_controller.descreverErro(e));
      return;
    }

    if (!mounted) return;
    setState(() => _estaCarregando = false);

    if (editaisDisponiveis.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum edital disponível no momento.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101820),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Selecione o Edital',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: editaisDisponiveis.length,
                  itemBuilder: (context, index) {
                    final edital = editaisDisponiveis[index];
                    final cargo = edital['cargo'] ?? '';
                    final nivel = edital['nivel'] ?? '';
                    return ListTile(
                      leading: const Icon(
                        Icons.assignment,
                        color: AppCores.amareloBizzu,
                      ),
                      title: Text(
                        (edital['orgao'] ?? '').isEmpty
                            ? 'Edital sem órgão'
                            : edital['orgao']!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        nivel.isEmpty ? cargo : '$cargo - Nível $nivel',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _importarDetalhesDoEditalSelecionado(
                          edital['id'] ?? '',
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _importarDetalhesDoEditalSelecionado(String id) async {
    if (!mounted) return;
    if (id.isEmpty) {
      _mostrarErro(
        'Edital sem identificador válido. Não foi possível importar.',
      );
      return;
    }

    setState(() => _estaCarregando = true);

    Map<String, dynamic>? dadosProcessados;
    String? erro;
    try {
      dadosProcessados = await _controller.buscarEProcessarEdital(id);
    } catch (e, st) {
      debugPrint('Erro ao importar edital $id: $e\n$st');
      erro = _controller.descreverErro(e);
    }

    if (!mounted) return;
    setState(() => _estaCarregando = false);

    if (dadosProcessados == null) {
      _mostrarErro(
        'Falha ao importar o edital. ${erro ?? 'Nenhum dado retornado pela API.'}',
      );
      return;
    }

    final dados = dadosProcessados;
    final materiasValue = dados['materias'];
    final materias = materiasValue is List<Map<String, dynamic>>
        ? materiasValue
        : <Map<String, dynamic>>[];

    setState(() {
      _nomeController.text = dados['orgao']?.toString() ?? '';
      _cargoController.text = dados['cargo']?.toString() ?? '';

      final dataProva = dados['dataProva']?.toString() ?? '';
      if (dataProva.isNotEmpty) {
        _dataController.text = dataProva;
      }

      _materiasComAssuntosDaAPI = materias;

      _materiasSelecionadas.clear();
      for (final materia in materias) {
        final nomeMateria = materia['nome']?.toString() ?? '';
        if (nomeMateria.isEmpty) continue;
        _materiasSelecionadas.add(nomeMateria);

        if (!_todasAsMaterias.contains(nomeMateria)) {
          _todasAsMaterias.add(nomeMateria);
        }
      }
    });

    final totalAssuntos = materias.fold<int>(0, (soma, m) {
      final assuntos = m['assuntos'];
      return soma + (assuntos is List ? assuntos.length : 0);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          materias.isEmpty
              ? 'Edital importado, mas sem matérias cadastradas.'
              : 'Edital importado: ${materias.length} matéria(s), '
                    '$totalAssuntos assunto(s).',
        ),
        backgroundColor: materias.isEmpty ? Colors.orange : Colors.green,
      ),
    );
  }

  void _abrirSelecaoDeMaterias() {
    _novaMateriaController.clear();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101820),
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16.0,
                  right: 16.0,
                  top: 24.0,
                  bottom:
                      MediaQuery.viewInsetsOf(context).bottom +
                      MediaQuery.viewPaddingOf(context).bottom +
                      24.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Selecione ou Adicione Matérias',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _novaMateriaController,
                            style: const TextStyle(color: Colors.white),
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              hintText: 'Digite uma matéria nova...',
                              hintStyle: const TextStyle(color: Colors.grey),
                              filled: true,
                              fillColor: Colors.white12,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: AppCores.amareloBizzu,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.add, color: Colors.black),
                            onPressed: () {
                              final novaMateria = _novaMateriaController.text
                                  .trim();
                              if (novaMateria.isNotEmpty) {
                                setModalState(() {
                                  if (!_todasAsMaterias.contains(novaMateria)) {
                                    _todasAsMaterias.insert(0, novaMateria);
                                  }
                                  if (!_materiasSelecionadas.contains(
                                    novaMateria,
                                  )) {
                                    _materiasSelecionadas.add(novaMateria);
                                  }
                                });
                                setState(() {});
                                _novaMateriaController.clear();
                                FocusManager.instance.primaryFocus?.unfocus();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    _carregandoMateriasGerais
                        ? const Expanded(
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppCores.amareloBizzu,
                              ),
                            ),
                          )
                        : Expanded(
                            child: ListView.builder(
                              itemCount: _todasAsMaterias.length,
                              itemBuilder: (context, index) {
                                final materia = _todasAsMaterias[index];
                                final isSelected = _materiasSelecionadas
                                    .contains(materia);

                                return CheckboxListTile(
                                  title: Text(
                                    materia,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                    ),
                                  ),
                                  value: isSelected,
                                  activeColor: AppCores.amareloBizzu,
                                  checkColor: Colors.black,
                                  side: const BorderSide(color: Colors.grey),
                                  onChanged: (bool? value) {
                                    setModalState(() {
                                      if (value == true) {
                                        _materiasSelecionadas.add(materia);
                                      } else {
                                        _materiasSelecionadas.remove(materia);
                                      }
                                    });
                                    setState(() {});
                                  },
                                );
                              },
                            ),
                          ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppCores.amareloBizzu,
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: const Text(
                        'Confirmar',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _salvarDados() async {
    if (_materiasSelecionadas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione pelo menos uma matéria.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final usuarioId = FirebaseAuth.instance.currentUser?.uid;
    if (usuarioId == null) {
      _mostrarErro('Sessão expirada. Faça login novamente para salvar.');
      return;
    }

    if (widget.concursoParaEditar == null) {
      late final List<ConcursoModel> atuais;
      try {
        atuais = await ConcursoRepository().buscarConcursos(usuarioId, relancarErro: true);
      } catch (e) {
        if (mounted) _mostrarErro(_controller.descreverErro(e));
        return;
      }
      if (!mounted) return;
      final plano = PlanoController.instance;
      if (!plano.podeCriarNovoConcurso(atuais.length)) {
        await UpgradeProBottomSheet.exibir(context,
          tituloRecurso: 'Limite de concursos',
          descricaoBloqueio: 'Seu plano ${plano.nomePlanoAtual} permite até ${plano.definicaoAtual.limites.concursosAtivos} concurso(s) ativo(s).');
        return;
      }
    }

    setState(() => _estaCarregando = true);

    bool sucesso = false;
    String? mensagemErro;
    final materiasFormatadas = _materiasSelecionadas.join('|');

    try {
      if (widget.concursoParaEditar == null) {
        if (_materiasComAssuntosDaAPI.isNotEmpty) {
          await _controller.salvarConcursoImportado(
            nome: _nomeController.text.trim(),
            cargo: _cargoController.text.trim(),
            dataProva: _dataController.text.trim(),
            materiasSelecionadas: _materiasSelecionadas,
            materiasDaApi: _materiasComAssuntosDaAPI,
            usuarioId: usuarioId,
          );
          sucesso = true;
        } else {
          sucesso = await _controller.salvarNovoConcurso(
            nome: _nomeController.text.trim(),
            cargo: _cargoController.text.trim(),
            dataProva: _dataController.text.trim(),
            materias: materiasFormatadas,
            usuarioId: usuarioId,
          );
        }
      } else {
        sucesso = await _controller.atualizarConcurso(
          id: widget.concursoParaEditar!.id!,
          nome: _nomeController.text.trim(),
          cargo: _cargoController.text.trim(),
          dataProva: _dataController.text.trim(),
          materias: materiasFormatadas,
          usuarioId: usuarioId,
        );
      }
    } catch (e, st) {
      debugPrint('Erro ao salvar concurso: $e\n$st');
      mensagemErro = _controller.descreverErro(e);
    }

    if (!mounted) return;
    setState(() => _estaCarregando = false);

    if (sucesso) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.concursoParaEditar == null
                ? 'Concurso cadastrado com sucesso!'
                : 'Concurso atualizado com sucesso!',
          ),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } else {
      _mostrarErro(mensagemErro ?? 'Erro ao salvar. Tente novamente.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditando = widget.concursoParaEditar != null;

    return Scaffold(
      backgroundColor: const Color(0xFF02080C),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 90,
        centerTitle: true,
        title: Image.asset(
          'assets/images/logo_horizontal.png',
          height: 120,
          width: 160,
          fit: BoxFit.contain,
        ),
        iconTheme: const IconThemeData(color: AppCores.amareloBizzu),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 32.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEditando ? 'Editar concurso' : 'Novo concurso',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 32),

                CampoTextoCustomizado(
                  controller: _nomeController,
                  hintText: 'Nome do concurso',
                  icone: Icons.account_balance,
                  textCapitalization: TextCapitalization.words,
                  paddingBottom: 16.0,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Campo obrigatório'
                      : null,
                ),

                CampoTextoCustomizado(
                  controller: _dataController,
                  hintText: 'Data da prova',
                  icone: Icons.calendar_month,
                  readOnly: true,
                  onTap: () => _selecionarData(context),
                  paddingBottom: 16.0,
                  validator: (value) => value == null || value.isEmpty
                      ? 'Campo obrigatório'
                      : null,
                ),

                CampoTextoCustomizado(
                  controller: _cargoController,
                  hintText: 'Cargo do concurso',
                  icone: Icons.work_outline,
                  textCapitalization: TextCapitalization.sentences,
                  paddingBottom: 16.0,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Campo obrigatório'
                      : null,
                ),

                GestureDetector(
                  onTap: _abrirSelecaoDeMaterias,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    margin: const EdgeInsets.only(bottom: 24.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101820),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _materiasSelecionadas.isNotEmpty
                            ? AppCores.amareloBizzu
                            : Colors.white12,
                        width: _materiasSelecionadas.isNotEmpty ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.menu_book,
                              color: Color(0xFF415A77),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _materiasSelecionadas.isEmpty
                                  ? 'Selecione as matérias'
                                  : 'Matérias do concurso',
                              style: TextStyle(
                                color: _materiasSelecionadas.isEmpty
                                    ? Colors.grey
                                    : AppCores.amareloBizzu,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        if (_materiasSelecionadas.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _materiasSelecionadas.map((materia) {
                              return Chip(
                                label: Text(
                                  materia,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                backgroundColor: AppCores.amareloBizzu,
                                deleteIconColor: Colors.black,
                                onDeleted: () {
                                  setState(() {
                                    _materiasSelecionadas.remove(materia);
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                ListenableBuilder(
                  listenable: PlanoController.instance,
                  builder: (context, _) => OutlinedButton.icon(
                  onPressed: _abrirMenuDeImportacao,
                  icon: Icon(
                    PlanoController.instance.podeUsar('importarCatalogoEditais')
                        ? Icons.file_upload_outlined : Icons.lock_outline,
                    color: AppCores.amareloBizzu,
                  ),
                  label: Text(
                    PlanoController.instance.podeUsar('importarCatalogoEditais')
                        ? 'Importar Edital' : 'Importar Edital • PRO',
                    style: const TextStyle(
                      color: AppCores.amareloBizzu,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(
                      color: AppCores.amareloBizzu,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                )),

                if (!isEditando) ...[
                  const SizedBox(height: 12),
                  ListenableBuilder(
                    listenable: PlanoController.instance,
                    builder: (context, _) => OutlinedButton.icon(
                    onPressed: () async {
                      final plano = PlanoController.instance;
                      if (!plano.podeUsar('cadastrarComIa') || plano.limiteIaExtrairDia == 0) {
                        await UpgradeProBottomSheet.exibir(context,
                          tituloRecurso: 'Cadastrar com IA',
                          descricaoBloqueio: 'A extração de edital com IA não está incluída no seu plano atual.');
                        return;
                      }
                      final salvo = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CadastroConcursoIaView(),
                        ),
                      );
                      if (salvo == true && context.mounted) {
                        Navigator.pop(context, true);
                      }
                    },
                    icon: Icon(
                      PlanoController.instance.podeUsar('cadastrarComIa') &&
                              PlanoController.instance.limiteIaExtrairDia != 0
                          ? Icons.auto_awesome : Icons.lock_outline,
                      color: AppCores.amareloBizzu,
                    ),
                    label: Text(PlanoController.instance.podeUsar('cadastrarComIa') &&
                            PlanoController.instance.limiteIaExtrairDia != 0
                        ? 'Cadastrar com IA (PDF)' : 'Cadastrar com IA (PDF) • PRO'),
                  )),
                ],

                const SizedBox(height: 20),

                _estaCarregando
                    ? const Center(
                        child: CircularProgressIndicator.adaptive(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppCores.amareloBizzu,
                          ),
                        ),
                      )
                    : BotaoCustomizado(
                        texto: isEditando ? 'Salvar Alterações' : 'Cadastrar',
                        onPressed: _salvarDados,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
