import 'dart:typed_data';
import 'package:bizzu_concursos/controllers/cadastro_concurso_ia_controller.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/models/repositories/edital_repository.dart';
import 'package:bizzu_concursos/models/repositories/concurso_repository.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class CadastroConcursoIaView extends StatefulWidget {
  const CadastroConcursoIaView({super.key});
  @override
  State<CadastroConcursoIaView> createState() => _CadastroConcursoIaViewState();
}

class _CadastroConcursoIaViewState extends State<CadastroConcursoIaView> {
  static const _corFundo = Color(0xFF02080C);
  static const _corSuperficie = Color(0xFF101820);
  static const _corBordaSutil = Colors.white12;
  static const _corBordaCampo = Colors.white24;
  static const _corTextoSecundario = Color(0xFFB8C4CE);

  final fluxo = CadastroConcursoIaController();
  final orgao = TextEditingController();
  final cargo = TextEditingController();
  final data = TextEditingController();
  final busca = TextEditingController();
  final materias = <String, List<String>>{};
  Uint8List? _ultimoPdfBytes;
  String? _ultimoPdfNome;
  bool ocupado = false;
  String? erro;
  int etapa = 0;

  bool get _temPdfSelecionado =>
      fluxo.pdfBase64 != null ||
      (_ultimoPdfBytes != null && _ultimoPdfNome != null);

  @override
  void dispose() {
    orgao.dispose();
    cargo.dispose();
    data.dispose();
    busca.dispose();
    super.dispose();
  }

  ButtonStyle get _estiloBotaoPrimario => ElevatedButton.styleFrom(
    backgroundColor: AppCores.amareloBizzu,
    foregroundColor: Colors.black,
    disabledBackgroundColor: AppCores.amareloBizzu.withValues(alpha: 0.35),
    disabledForegroundColor: Colors.black54,
    minimumSize: const Size.fromHeight(50),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
  );

  ButtonStyle get _estiloBotaoSecundario => OutlinedButton.styleFrom(
    foregroundColor: Colors.white,
    disabledForegroundColor: Colors.white38,
    minimumSize: const Size.fromHeight(48),
    side: const BorderSide(color: Colors.white38, width: 1.2),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
  );

  InputDecoration _decoracaoCampo(
    String label, {
    String? hint,
    IconData? icone,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: _corTextoSecundario),
      floatingLabelStyle: const TextStyle(color: AppCores.amareloBizzu),
      hintStyle: const TextStyle(color: _corTextoSecundario),
      prefixIcon: icone != null
          ? Icon(icone, color: AppCores.amareloBizzu)
          : null,
      filled: true,
      fillColor: _corSuperficie,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _corBordaCampo),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppCores.amareloBizzu, width: 1.8),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _corBordaCampo),
      ),
    );
  }

  Future<void> executar(Future<void> Function() tarefa) async {
    final plano = PlanoController.instance;
    if (!plano.podeUsar('cadastrarComIa') || plano.limiteIaExtrairDia == 0) {
      await _abrirBloqueioIa();
      return;
    }
    setState(() {
      ocupado = true;
      erro = null;
    });
    try {
      await tarefa();
    } catch (e) {
      if (e is ApiException && e.mensagem == 'PLANO_RECURSO_BLOQUEADO') {
        if (mounted) await _abrirBloqueioIa();
      } else if (mounted) {
        setState(() => erro = fluxo.cadastro.descreverErro(e));
      }
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> _abrirBloqueioIa() => UpgradeProBottomSheet.exibir(context,
    tituloRecurso: 'Cadastrar com IA',
    descricaoBloqueio: 'A extração de edital com IA não está incluída no seu plano atual.');

  Future<void> selecionar() => executar(() async {
    final arquivo = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (arquivo == null) return;
    if ((await arquivo.length() ?? 0) > 3200000) {
      throw const FormatException('Selecione um PDF de até 3,2 MB.');
    }
    final bytes = await arquivo.readAsBytes();
    _ultimoPdfBytes = bytes;
    _ultimoPdfNome = arquivo.name;
    await fluxo.selecionarPdf(bytes, arquivo.name);
    if (mounted) setState(() => etapa = 1);
  });

  Future<void> _reanalisarPdfAtual() => executar(() async {
    final bytes = _ultimoPdfBytes;
    final nome = _ultimoPdfNome;
    if (bytes == null || nome == null) return;
    await fluxo.selecionarPdf(bytes, nome);
    if (mounted) setState(() => etapa = 1);
  });

  Future<void> _reexecutarEtapaAtual() async {
    if (ocupado) return;
    if (etapa == 0) {
      await _reanalisarPdfAtual();
      return;
    }
    if (etapa == 1) {
      if (fluxo.cargoAlvo != null) {
        await extrair(fluxo.cargoAlvo!);
      } else {
        await _reanalisarPdfAtual();
      }
      return;
    }
    if (etapa == 2 && fluxo.cargoAlvo != null) {
      await extrair(fluxo.cargoAlvo!);
    }
  }

  Future<void> extrair(String nome) => executar(() async {
    await fluxo.extrair(nome);
    final detalhes = fluxo.detalhes!;
    orgao.text = (detalhes['orgao'] ?? fluxo.cargos?['orgao'] ?? '').toString();
    cargo.text = (detalhes['cargo'] ?? nome).toString();
    data.text = fluxo.cadastro.normalizarDataProva(detalhes['dataProva']);
    materias
      ..clear()
      ..addAll(fluxo.cadastro.agruparAssuntosPorMateria(detalhes['materias']));
    if (mounted) setState(() => etapa = 2);
  });

  Future<void> escolherData() async {
    final selecionada = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppCores.amareloBizzu,
              onPrimary: Colors.black,
              surface: _corSuperficie,
              onSurface: Colors.white,
            ),
            dialogTheme: const DialogThemeData(backgroundColor: _corFundo),
          ),
          child: child!,
        );
      },
    );
    if (selecionada != null) {
      data.text = fluxo.cadastro.formatarDataParaExibicao(selecionada);
    }
  }

  Future<void> salvar() => executar(() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw const FormatException('Sessão expirada. Entre novamente.');
    }
    final atuais = await ConcursoRepository().buscarConcursos(uid, relancarErro: true);
    if (!PlanoController.instance.podeCriarNovoConcurso(atuais.length)) {
      if (mounted) {
        await UpgradeProBottomSheet.exibir(context,
          tituloRecurso: 'Limite de concursos',
          descricaoBloqueio: 'Seu plano permite até ${PlanoController.instance.definicaoAtual.limites.concursosAtivos} concurso(s) ativo(s).');
      }
      return;
    }
    await fluxo.salvar(
      usuarioId: uid,
      orgao: orgao.text,
      cargo: cargo.text,
      dataProva: data.text,
      materias: materias,
    );
    if (mounted) Navigator.pop(context, true);
  });

  Widget _construirBannerErro(String mensagem) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.error_outline,
                  color: Colors.redAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  mensagem,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (_temPdfSelecionado) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: ocupado ? null : _reexecutarEtapaAtual,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppCores.amareloBizzu,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: AppCores.amareloBizzu.withValues(
                    alpha: 0.35,
                  ),
                  disabledForegroundColor: Colors.black54,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Tentar novamente'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cargos = (fluxo.cargos?['cargos'] as List? ?? [])
        .whereType<Map>()
        .where(
          (e) => (e['nome'] ?? '').toString().toLowerCase().contains(
            busca.text.toLowerCase(),
          ),
        )
        .toList();
    final dataEdital = fluxo.cadastro.normalizarDataProva(
      fluxo.cargos?['dataProva'],
    );

    return Scaffold(
      backgroundColor: _corFundo,
      appBar: AppBar(
        title: const Text(
          'Edital com IA',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppCores.fundoPrimario,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          if (_temPdfSelecionado) ...[
            IconButton(
              onPressed: ocupado ? null : _reexecutarEtapaAtual,
              icon: const Icon(Icons.refresh, color: AppCores.amareloBizzu),
              tooltip: etapa == 1 && fluxo.cargoAlvo != null
                  ? 'Tentar novamente'
                  : 'Reanalisar edital',
            ),
            IconButton(
              onPressed: ocupado ? null : selecionar,
              icon: const Icon(
                Icons.upload_file_outlined,
                color: Colors.white,
              ),
              tooltip: 'Selecionar outro PDF',
            ),
          ],
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
          if (erro != null) _construirBannerErro(erro!),
          if (ocupado)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: _corSuperficie,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppCores.amareloBizzu.withValues(alpha: 0.45),
                ),
              ),
              child: const Column(
                children: [
                  CircularProgressIndicator(color: AppCores.amareloBizzu),
                  SizedBox(height: 14),
                  Text(
                    'Analisando o edital...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Isso pode levar alguns instantes.',
                    style: TextStyle(color: _corTextoSecundario, fontSize: 13),
                  ),
                ],
              ),
            ),
          if (etapa == 0) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _corSuperficie,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _corBordaSutil),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        color: AppCores.amareloBizzu,
                        size: 24,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Importação inteligente de edital',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Selecione um PDF de até 3,2 MB. A análise pode levar alguns minutos.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'A IA identifica os cargos disponíveis e extrai as matérias e assuntos para você revisar antes de salvar.',
                    style: TextStyle(
                      color: _corTextoSecundario,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: ocupado ? null : selecionar,
              style: _estiloBotaoPrimario,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Selecionar PDF'),
            ),
          ],
          if (etapa == 1) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _corSuperficie,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _corBordaSutil),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Edital analisado',
                    style: TextStyle(
                      color: AppCores.amareloBizzu,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Órgão: ${fluxo.cargos?['orgao'] ?? 'Não identificado'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Data da prova: ${dataEdital.isEmpty ? 'Não informada' : dataEdital}',
                    style: const TextStyle(
                      color: _corTextoSecundario,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: busca,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: Colors.white),
              cursorColor: AppCores.amareloBizzu,
              decoration: _decoracaoCampo(
                'Buscar cargo',
                hint: 'Digite para filtrar os cargos',
                icone: Icons.search,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Selecione o cargo desejado',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (cargos.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Nenhum cargo encontrado para este filtro.',
                  style: TextStyle(color: _corTextoSecundario, fontSize: 14),
                ),
              ),
            ...cargos.map((item) {
              final nomeCargo = '${item['nome'] ?? ''}';
              final nivel = '${item['nivel'] ?? ''}'.trim();
              final selecionado = fluxo.cargoAlvo == nomeCargo;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: _corSuperficie,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selecionado
                        ? AppCores.amareloBizzu
                        : _corBordaSutil,
                    width: selecionado ? 2 : 1,
                  ),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Icons.work_outline,
                    color: selecionado
                        ? AppCores.amareloBizzu
                        : _corTextoSecundario,
                  ),
                  title: Text(
                    nomeCargo,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: nivel.isEmpty
                      ? null
                      : Text(
                          nivel,
                          style: const TextStyle(
                            color: _corTextoSecundario,
                            fontSize: 13,
                          ),
                        ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: selecionado
                        ? AppCores.amareloBizzu
                        : _corTextoSecundario,
                  ),
                  onTap: ocupado ? null : () => extrair(nomeCargo),
                ),
              );
            }),
            if (fluxo.cargoAlvo != null) ...[
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: ocupado ? null : () => extrair(fluxo.cargoAlvo!),
                style: _estiloBotaoPrimario,
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente o cargo selecionado'),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: ocupado
                  ? null
                  : () => setState(() {
                      erro = null;
                      etapa = 0;
                    }),
              style: _estiloBotaoSecundario,
              icon: const Icon(Icons.upload_file),
              label: const Text('Selecionar outro PDF'),
            ),
          ],
          if (etapa == 2) ...[
            TextField(
              controller: orgao,
              style: const TextStyle(color: Colors.white),
              cursorColor: AppCores.amareloBizzu,
              decoration: _decoracaoCampo(
                'Órgão',
                hint: 'Nome do órgão ou banca',
                icone: Icons.account_balance,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: cargo,
              style: const TextStyle(color: Colors.white),
              cursorColor: AppCores.amareloBizzu,
              decoration: _decoracaoCampo(
                'Cargo',
                hint: 'Cargo do concurso',
                icone: Icons.work_outline,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: data,
              readOnly: true,
              onTap: escolherData,
              style: const TextStyle(color: Colors.white),
              cursorColor: AppCores.amareloBizzu,
              decoration: _decoracaoCampo(
                'Data da prova',
                hint: 'Selecione a data',
                icone: Icons.calendar_month,
              ),
            ),
            for (final aviso
                in fluxo.detalhes?['avisosCompletude'] as List? ?? [])
              if (aviso is String && aviso.trim().isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orangeAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.orangeAccent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.orangeAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          aviso,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Matérias e assuntos',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${materias.length} ${materias.length == 1 ? 'matéria' : 'matérias'}',
                  style: const TextStyle(
                    color: _corTextoSecundario,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...materias.keys.toList().map((nome) {
              final assuntos = materias[nome]!;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    backgroundColor: _corSuperficie,
                    collapsedBackgroundColor: _corSuperficie,
                    iconColor: AppCores.amareloBizzu,
                    collapsedIconColor: _corTextoSecundario,
                    textColor: AppCores.amareloBizzu,
                    collapsedTextColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(
                        color: AppCores.amareloBizzu,
                        width: 1.5,
                      ),
                    ),
                    collapsedShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: _corBordaSutil),
                    ),
                    title: Text(
                      nome,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      '${assuntos.length} ${assuntos.length == 1 ? 'assunto' : 'assuntos'}',
                      style: const TextStyle(
                        color: _corTextoSecundario,
                        fontSize: 13,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      tooltip: 'Remover matéria',
                      onPressed: () => setState(() => materias.remove(nome)),
                    ),
                    children: [
                      const Divider(color: Colors.white12, height: 1),
                      ...assuntos.toList().map(
                        (assunto) => ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(
                            left: 20,
                            right: 8,
                          ),
                          title: Text(
                            assunto,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: _corTextoSecundario,
                              size: 18,
                            ),
                            tooltip: 'Remover assunto',
                            onPressed: () =>
                                setState(() => materias[nome]!.remove(assunto)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: ocupado ? null : salvar,
              style: _estiloBotaoPrimario,
              icon: const Icon(Icons.check),
              label: const Text('Salvar concurso'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: ocupado
                  ? null
                  : () => setState(() {
                      erro = null;
                      etapa = 1;
                    }),
              style: _estiloBotaoSecundario,
              icon: const Icon(Icons.arrow_back),
              label: const Text('Voltar para os cargos'),
            ),
          ],
        ],
        ),
      ),
    );
  }
}
