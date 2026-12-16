import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/widgets/atalho_material.dart';
import 'package:bizzu_concursos/views/widgets/novo_material_bottom_sheet.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class MateriaisEstudoView extends StatefulWidget {
  final bool isTab;

  const MateriaisEstudoView({super.key, this.isTab = false});

  @override
  State<MateriaisEstudoView> createState() => _MateriaisEstudoViewState();
}

class _MateriaisEstudoViewState extends State<MateriaisEstudoView> {
  static const _tipos = {
    'todos': 'Todos',
    'video': 'Vídeo',
    'pdf': 'PDF',
    'imagem': 'Imagem',
    'zip': 'ZIP',
    'site': 'Curso / Site',
    'outro': 'Outro',
  };
  final _controller = MaterialEstudoController();
  final Set<String> _excluindoIds = {};
  late final Stream<List<MaterialEstudoModel>> _materiais;
  String _busca = '';
  String _tipo = 'todos';

  @override
  void initState() {
    super.initState();
    _materiais = _controller.streamMateriais();
  }

  void _mensagem(String texto, {bool erro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: erro ? Colors.redAccent : null,
      ),
    );
  }

  Future<void> _abrir(MaterialEstudoModel material) async {
    await abrirMaterialComConfirmacao(context, _controller, material);
  }

  Future<bool> _confirmarExclusao(MaterialEstudoModel material) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: const Text(
          'Apagar material?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          material.isAnexo
              ? 'Tem certeza que deseja excluir este anexo? O arquivo também será removido da nuvem.'
              : 'Tem certeza que deseja excluir este material?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apagar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    return confirmou == true;
  }

  Future<void> _excluir(MaterialEstudoModel material) async {
    setState(() => _excluindoIds.add(material.id));
    try {
      await _controller.excluirMaterial(material);
      _mensagem('Material apagado.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _excluindoIds.remove(material.id));
      _mensagem('Não foi possível apagar o material.', erro: true);
    }
  }

  Future<void> _novoMaterial() async {
    if (!PlanoController.instance.podeUsar('materiaisEstudo')) {
      await UpgradeProBottomSheet.exibir(context,
        tituloRecurso: 'Meus Materiais',
        descricaoBloqueio: 'A central de materiais não está incluída no seu plano atual.');
      return;
    }
    final salvo = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF101820),
      builder: (context) => NovoMaterialBottomSheet(controller: _controller),
    );
    if (salvo == true) _mensagem('Material salvo.');
  }

  Widget _badgeTipo(MaterialEstudoModel item) {
    final cor = corBadgeTipoMaterial(item.tipo);
    final multiplasImagens =
        item.isAnexo && item.tipo == 'imagem' && item.quantidadeAnexos > 1;
    final rotulo = multiplasImagens
        ? '${item.quantidadeAnexos} imagens'
        : rotuloTipoMaterial(item.tipo);
    final tamanho = item.isAnexo && item.tamanhoTotalBytes > 0
        ? AnexoMaterialHelper.formatarTamanho(item.tamanhoTotalBytes)
        : null;

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: cor.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.isAnexo) ...[
                Icon(
                  multiplasImagens
                      ? Icons.photo_library_outlined
                      : Icons.attach_file,
                  size: 11,
                  color: cor,
                ),
                const SizedBox(width: 3),
              ],
              Text(
                rotulo,
                style: TextStyle(
                  color: cor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        if (tamanho != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              tamanho,
              style: const TextStyle(
                color: Color(0xFFB8C4CE),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PlanoController.instance,
    builder: (context, _) => !PlanoController.instance.podeUsar('materiaisEstudo')
        ? Scaffold(
            backgroundColor: const Color(0xFF02080C),
            appBar: widget.isTab ? null : AppBar(title: const Text('Meus Materiais')),
            body: const PlanoBloqueioCard(
              titulo: 'Meus Materiais',
              descricao: 'A central de materiais não está incluída no seu plano atual.',
            ),
          )
        : Scaffold(
    resizeToAvoidBottomInset: false,
    backgroundColor: widget.isTab
        ? const Color(0xFF02080C)
        : const Color(0xFF121212),
    appBar: widget.isTab
        ? null
        : AppBar(
            backgroundColor: const Color(0xFF1E1E1E),
            iconTheme: const IconThemeData(color: AppCores.amareloBizzu),
            title: const Text(
              'Meus Materiais',
              style: TextStyle(color: Colors.white),
            ),
          ),
    floatingActionButton: FloatingActionButton(
      onPressed: _novoMaterial,
      backgroundColor: AppCores.amareloBizzu,
      child: const Icon(Icons.add, color: Colors.black),
    ),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          if (widget.isTab)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Meus Materiais',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: TextField(
              style: const TextStyle(color: Colors.white),
              onChanged: (valor) => setState(() => _busca = valor),
              decoration: InputDecoration(
                hintText: 'Buscar por título, matéria, assunto ou arquivo',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _tipos.entries
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: item.key == 'todos'
                            ? null
                            : Icon(
                                iconeTipoMaterial(item.key),
                                size: 16,
                                color: _tipo == item.key
                                    ? Colors.black
                                    : corBadgeTipoMaterial(item.key),
                              ),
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
                        backgroundColor: const Color(0xFF1E1E1E),
                        side: BorderSide(
                          color: _tipo == item.key
                              ? AppCores.amareloBizzu
                              : Colors.white24,
                        ),
                        onSelected: (_) => setState(() => _tipo = item.key),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<MaterialEstudoModel>>(
              stream: _materiais,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Erro ao carregar materiais.',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppCores.amareloBizzu,
                    ),
                  );
                }
                final todos = snapshot.data!;
                final itens = MaterialEstudoController.filtrarMateriais(
                  todos,
                  busca: _busca,
                  tipo: _tipo,
                ).where((item) => !_excluindoIds.contains(item.id)).toList();
                if (itens.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        todos.isEmpty
                            ? 'Seus links e anexos salvos ao finalizar estudos ou adicionados no + aparecerão aqui.'
                            : 'Nenhum material encontrado para estes filtros.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.swipe_left,
                            color: Colors.white38,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Deslize para a esquerda para apagar',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                        itemCount: itens.length,
                        itemBuilder: (context, index) {
                          final item = itens[index];
                          final detalheOrigem = item.isAnexo
                              ? (item.tipo == 'imagem' &&
                                        item.quantidadeAnexos > 1
                                    ? resumoAnexoMaterial(item)
                                    : (item.nomeArquivo ?? 'Arquivo anexado'))
                              : (Uri.tryParse(item.url)?.host ?? item.url);
                          final corIcone = item.isAnexo
                              ? corBadgeTipoMaterial(item.tipo)
                              : AppCores.amareloBizzu;
                          return Dismissible(
                            key: Key(item.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) => _confirmarExclusao(item),
                            onDismissed: (_) => _excluir(item),
                            background: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E1E),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: ListTile(
                                onTap: () => _abrir(item),
                                contentPadding: const EdgeInsets.all(16),
                                leading: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: corIcone.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    iconeTipoMaterial(item.tipo),
                                    color: corIcone,
                                  ),
                                ),
                                title: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _badgeTipo(item),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.materia,
                                      style: const TextStyle(
                                        color: AppCores.amareloBizzu,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.titulo,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (item.assunto.isNotEmpty &&
                                        item.titulo.trim() !=
                                            item.assunto.trim())
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          item.assunto,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        detalheOrigem,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white38,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: IconButton(
                                  icon: Icon(
                                    item.isAnexo
                                        ? (item.tipo == 'imagem'
                                              ? Icons.visibility_outlined
                                              : Icons.file_open_outlined)
                                        : Icons.open_in_new,
                                    color: Colors.white70,
                                  ),
                                  tooltip: item.isAnexo
                                      ? 'Abrir anexo'
                                      : 'Abrir link',
                                  onPressed: () => _abrir(item),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  ));
}
