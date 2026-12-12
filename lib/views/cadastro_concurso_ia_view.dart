import 'package:bizzu_concursos/controllers/cadastro_concurso_ia_controller.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CadastroConcursoIaView extends StatefulWidget {
  const CadastroConcursoIaView({super.key});
  @override
  State<CadastroConcursoIaView> createState() => _CadastroConcursoIaViewState();
}

class _CadastroConcursoIaViewState extends State<CadastroConcursoIaView> {
  final fluxo = CadastroConcursoIaController();
  final orgao = TextEditingController();
  final cargo = TextEditingController();
  final data = TextEditingController();
  final busca = TextEditingController();
  final materias = <String, List<String>>{};
  bool ocupado = false;
  String? erro;
  int etapa = 0;

  @override
  void dispose() {
    orgao.dispose();
    cargo.dispose();
    data.dispose();
    busca.dispose();
    super.dispose();
  }

  Future<void> executar(Future<void> Function() tarefa) async {
    setState(() {
      ocupado = true;
      erro = null;
    });
    try {
      await tarefa();
    } catch (e) {
      if (mounted) setState(() => erro = fluxo.cadastro.descreverErro(e));
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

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
    await fluxo.selecionarPdf(bytes, arquivo.name);
    if (mounted) setState(() => etapa = 1);
  });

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
    await fluxo.salvar(
      usuarioId: uid,
      orgao: orgao.text,
      cargo: cargo.text,
      dataProva: data.text,
      materias: materias,
    );
    if (mounted) Navigator.pop(context, true);
  });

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
    return Scaffold(
      backgroundColor: const Color(0xFF02080C),
      appBar: AppBar(
        title: const Text('Cadastrar com IA (PDF)'),
        backgroundColor: const Color(0xFF101820),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (erro != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                erro!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          if (ocupado)
            const Column(
              children: [
                CircularProgressIndicator(color: AppCores.amareloBizzu),
                SizedBox(height: 12),
                Text('Analisando o edital...'),
              ],
            ),
          if (etapa == 0) ...[
            const Text(
              'Selecione um PDF de até 3,2 MB. A análise pode levar alguns minutos.',
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: ocupado ? null : selecionar,
              child: const Text('Selecionar PDF'),
            ),
          ],
          if (etapa == 1) ...[
            Text('Órgão: ${fluxo.cargos?['orgao'] ?? 'Não identificado'}'),
            Text('Data da prova: ${fluxo.cargos?['dataProva'] ?? ''}'),
            TextField(
              controller: busca,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Buscar cargo'),
            ),
            ...cargos.map(
              (item) => ListTile(
                title: Text('${item['nome'] ?? ''}'),
                subtitle: Text('${item['nivel'] ?? ''}'),
                onTap: ocupado ? null : () => extrair('${item['nome'] ?? ''}'),
              ),
            ),
            if (fluxo.cargoAlvo != null)
              TextButton(
                onPressed: ocupado ? null : () => extrair(fluxo.cargoAlvo!),
                child: const Text('Tentar novamente o cargo selecionado'),
              ),
          ],
          if (etapa == 2) ...[
            TextField(
              controller: orgao,
              decoration: const InputDecoration(labelText: 'Órgão'),
            ),
            TextField(
              controller: cargo,
              decoration: const InputDecoration(labelText: 'Cargo'),
            ),
            TextField(
              controller: data,
              readOnly: true,
              onTap: escolherData,
              decoration: const InputDecoration(labelText: 'Data da prova'),
            ),
            for (final aviso
                in fluxo.detalhes?['avisosCompletude'] as List? ?? [])
              if (aviso is String)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    aviso,
                    style: const TextStyle(color: Colors.orangeAccent),
                  ),
                ),
            const SizedBox(height: 16),
            const Text(
              'Matérias e assuntos',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            ...materias.keys.toList().map(
              (nome) => ExpansionTile(
                title: Text('$nome (${materias[nome]!.length} assuntos)'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => materias.remove(nome)),
                ),
                children: materias[nome]!
                    .toList()
                    .map(
                      (assunto) => ListTile(
                        title: Text(assunto),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => materias[nome]!.remove(assunto)),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            ElevatedButton(
              onPressed: ocupado ? null : salvar,
              child: const Text('Salvar concurso'),
            ),
          ],
        ],
      ),
    );
  }
}
