import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/timer_estudo_view.dart';
import 'package:bizzu_concursos/controllers/assunto_controller.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/views/widgets/atalho_material.dart';

class AssuntosMateriaView extends StatefulWidget {
  final ConcursoModel concurso;
  final String nomeMateria;

  const AssuntosMateriaView({
    super.key,
    required this.concurso,
    required this.nomeMateria,
  });

  @override
  State<AssuntosMateriaView> createState() => _AssuntosMateriaViewState();
}

class _AssuntosMateriaViewState extends State<AssuntosMateriaView> {
  final AssuntoController _controller = AssuntoController();
  late final Stream<List<MaterialEstudoModel>> _materiais;

  @override
  void initState() {
    super.initState();
    _materiais = MaterialEstudoController().streamMateriais();
  }

  void _exibirDialogoNovoAssunto() {
    final TextEditingController assuntoController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF101820),
          title: const Text(
            'Adicionar Assunto',
            style: TextStyle(color: Colors.white),
          ),
          content: TextField(
            controller: assuntoController,
            style: const TextStyle(color: Colors.white),
            textCapitalization: TextCapitalization.sentences,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Digite o tema para estudar...',
              hintStyle: const TextStyle(color: Colors.white54),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: AppCores.amareloBizzu.withValues(alpha: 0.5),
                ),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppCores.amareloBizzu),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppCores.amareloBizzu,
              ),
              onPressed: () async {
                if (assuntoController.text.trim().isNotEmpty &&
                    widget.concurso.id != null) {
                  await _controller.adicionarAssunto(
                    widget.concurso.id!,
                    widget.nomeMateria,
                    assuntoController.text.trim(),
                  );
                }
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text(
                'Adicionar',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmarExclusaoAssunto(
    String assuntoId,
    String nomeAssunto,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: const Text(
          'Excluir Assunto?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Deseja realmente apagar o assunto "$nomeAssunto"?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Excluir',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmar == true && widget.concurso.id != null) {
      await _controller.excluirAssunto(widget.concurso.id!, assuntoId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF02080C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101820),
        elevation: 0,
        iconTheme: const IconThemeData(color: AppCores.amareloBizzu),
        title: Text(
          widget.nomeMateria,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<MaterialEstudoModel>>(
          stream: _materiais,
          builder: (context, materiaisSnapshot) => StreamBuilder<QuerySnapshot>(
            stream: _controller.streamAssuntos(
              widget.concurso.id ?? '',
              widget.nomeMateria,
            ),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text(
                    'Erro ao carregar assuntos.',
                    style: TextStyle(color: Colors.red),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppCores.amareloBizzu,
                  ),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.library_books,
                        size: 64,
                        color: Colors.white24,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Nenhum assunto cadastrado',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: _exibirDialogoNovoAssunto,
                        icon: const Icon(Icons.add, color: Colors.black),
                        label: const Text(
                          'Adicionar Assunto',
                          style: TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppCores.amareloBizzu,
                        ),
                      ),
                    ],
                  ),
                );
              }

              final assuntos = snapshot.data!.docs;
              final materiais =
                  materiaisSnapshot.data ?? const <MaterialEstudoModel>[];
              assuntos.sort((a, b) {
                final dataA =
                    (a.data() as Map<String, dynamic>)['criadoEm'] ?? 0;
                final dataB =
                    (b.data() as Map<String, dynamic>)['criadoEm'] ?? 0;
                return dataA.compareTo(dataB);
              });

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: assuntos.length,
                itemBuilder: (context, index) {
                  final doc = assuntos[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final isConcluido = data['concluido'] ?? false;
                  final nomeAssunto = data['nome'] as String? ?? '';
                  final links = MaterialEstudoController.materiaisDoAssunto(
                    materiais,
                    widget.nomeMateria,
                    nomeAssunto,
                  );
                  final assuntoId = doc.id;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101820),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isConcluido
                            ? AppCores.amareloBizzu.withValues(alpha: 0.3)
                            : Colors.white12,
                      ),
                    ),
                    child: ListTile(
                      title: Text(
                        nomeAssunto,
                        style: TextStyle(
                          color: isConcluido ? Colors.grey : Colors.white,
                          decoration: isConcluido
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: links.isEmpty
                          ? null
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: AtalhoMaterial(materiais: links),
                            ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.play_circle_outline,
                              color: AppCores.amareloBizzu,
                              size: 24,
                            ),
                            tooltip: 'Estudar',
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => TimerEstudoView(
                                    concursoId: widget.concurso.id ?? '',
                                    materia: widget.nomeMateria,
                                    assunto: nomeAssunto,
                                  ),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            tooltip: 'Excluir',
                            onPressed: () => _confirmarExclusaoAssunto(
                              assuntoId,
                              nomeAssunto,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              isConcluido
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              color: isConcluido
                                  ? AppCores.amareloBizzu
                                  : Colors.white24,
                            ),
                            tooltip: isConcluido ? 'Desmarcar' : 'Concluir',
                            onPressed: () {
                              if (widget.concurso.id != null) {
                                _controller.alternarStatusConcluido(
                                  widget.concurso.id!,
                                  assuntoId,
                                  isConcluido,
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _exibirDialogoNovoAssunto,
        backgroundColor: AppCores.amareloBizzu,
        child: const Icon(Icons.add, color: Colors.black),
      ),
    );
  }
}
