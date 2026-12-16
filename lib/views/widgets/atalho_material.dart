import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/anexo_material_helper.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/widgets/visualizador_imagem_view.dart';

IconData iconeTipoMaterial(String tipo) => switch (tipo) {
  'video' => Icons.play_circle_outline,
  'pdf' => Icons.picture_as_pdf_outlined,
  'imagem' => Icons.image_outlined,
  'zip' => Icons.folder_zip_outlined,
  'site' => Icons.language,
  _ => Icons.link,
};

Color corBadgeTipoMaterial(String tipo) => switch (tipo) {
  'pdf' => const Color(0xFFE57373),
  'imagem' => const Color(0xFF4FC3F7),
  'zip' => const Color(0xFFFFB74D),
  'video' => const Color(0xFFBA68C8),
  'site' => const Color(0xFF81C784),
  _ => const Color(0xFFB0BEC5),
};

String rotuloTipoMaterial(String tipo) => switch (tipo) {
  'video' => 'Vídeo',
  'pdf' => 'PDF',
  'imagem' => 'Imagem',
  'zip' => 'ZIP',
  'site' => 'Curso / Site',
  _ => 'Outro',
};

String resumoAnexoMaterial(MaterialEstudoModel item) {
  final total = item.quantidadeAnexos;
  final tamanho = item.tamanhoTotalBytes > 0
      ? AnexoMaterialHelper.formatarTamanho(item.tamanhoTotalBytes)
      : null;
  if (item.tipo == 'imagem' && total > 1) {
    return [
      '$total imagens',
      ?tamanho,
    ].join(' · ');
  }
  return [
    rotuloTipoMaterial(item.tipo),
    ?tamanho,
  ].join(' · ');
}

Future<void> abrirMaterialComConfirmacao(
  BuildContext context,
  MaterialEstudoController controller,
  MaterialEstudoModel material,
) async {
  if (material.isAnexo) {
    await _abrirAnexo(context, controller, material);
    return;
  }

  final dominio = Uri.tryParse(material.url)?.host ?? '';
  final confirmado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF101820),
      title: const Text(
        'Sair do Bizzu Concursos?',
        style: TextStyle(color: Colors.white),
      ),
      content: Text(
        'Você sairá do app para abrir ${dominio.isEmpty ? material.url : dominio} '
        'em um aplicativo externo. Deseja continuar?',
        style: const TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppCores.amareloBizzu,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text(
            'Continuar',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
  if (confirmado != true || !context.mounted) return;
  try {
    await controller.abrirLink(material.url);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível abrir o link. Verifique seu navegador.',
        ),
        backgroundColor: Colors.redAccent,
      ),
    );
  }
}

Future<void> _abrirAnexo(
  BuildContext context,
  MaterialEstudoController controller,
  MaterialEstudoModel material,
) async {
  var dialogoAberto = true;
  final multiplos = material.quantidadeAnexos > 1;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: const Color(0xFF101820),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white12),
        ),
        content: Row(
          children: [
            const CircularProgressIndicator(color: AppCores.amareloBizzu),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                multiplos
                    ? 'Preparando ${material.quantidadeAnexos} imagens...'
                    : 'Abrindo anexo...',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  ).whenComplete(() => dialogoAberto = false);

  List<File>? arquivos;
  Object? erro;
  try {
    arquivos = await controller.obterArquivosAnexo(material);
  } catch (e) {
    erro = e;
  }

  if (dialogoAberto && context.mounted) {
    Navigator.of(context, rootNavigator: true).pop();
  }

  if (!context.mounted) return;

  if (erro != null || arquivos == null || arquivos.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          MaterialEstudoController.descreverErro(
            erro ?? StateError('Não foi possível abrir o anexo.'),
          ),
        ),
        backgroundColor: Colors.redAccent,
      ),
    );
    return;
  }

  if (material.tipo == 'imagem') {
    final metadados = material.todosAnexos;
    final itens = <ItemImagemGaleria>[];
    for (var i = 0; i < arquivos.length; i++) {
      final meta = i < metadados.length ? metadados[i] : null;
      final tamanho = meta != null && meta.tamanhoBytes > 0
          ? AnexoMaterialHelper.formatarTamanho(meta.tamanhoBytes)
          : null;
      final subtitulo = [
        if (meta != null && meta.nomeArquivo.isNotEmpty) meta.nomeArquivo,
        ?tamanho,
      ].join(' · ');
      itens.add(
        ItemImagemGaleria(
          arquivo: arquivos[i],
          subtitulo: subtitulo.isEmpty ? null : subtitulo,
        ),
      );
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            VisualizadorImagemView.galeria(titulo: material.titulo, itens: itens),
      ),
    );
    return;
  }

  try {
    await controller.abrirArquivoNativo(
      arquivos.first,
      mimeType: material.mimeType,
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(MaterialEstudoController.descreverErro(e)),
        backgroundColor: Colors.redAccent,
      ),
    );
  }
}

class AtalhoMaterial extends StatelessWidget {
  final List<MaterialEstudoModel> materiais;

  const AtalhoMaterial({super.key, required this.materiais});

  Future<void> _selecionar(BuildContext context) async {
    if (materiais.length == 1) {
      await abrirMaterialComConfirmacao(
        context,
        MaterialEstudoController(),
        materiais.first,
      );
      return;
    }
    final escolhido = await showModalBottomSheet<MaterialEstudoModel>(
      context: context,
      useSafeArea: true,
      backgroundColor: const Color(0xFF101820),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Materiais deste assunto',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: materiais.length,
                itemBuilder: (context, index) {
                  final item = materiais[index];
                  final subtitulo = item.isAnexo
                      ? (item.tipo == 'imagem' && item.quantidadeAnexos > 1
                            ? resumoAnexoMaterial(item)
                            : [
                                resumoAnexoMaterial(item),
                                ?item.nomeArquivo,
                              ].join(' · '))
                      : (Uri.tryParse(item.url)?.host ?? item.url);
                  return ListTile(
                    leading: Icon(
                      iconeTipoMaterial(item.tipo),
                      color: item.isAnexo
                          ? corBadgeTipoMaterial(item.tipo)
                          : AppCores.amareloBizzu,
                    ),
                    title: Text(
                      item.titulo,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      subtitulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white54),
                    ),
                    onTap: () => Navigator.pop(sheetContext, item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (escolhido != null && context.mounted) {
      await abrirMaterialComConfirmacao(
        context,
        MaterialEstudoController(),
        escolhido,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final unicoAnexo = materiais.length == 1 && materiais.first.isAnexo;
    return IconButton(
      icon: Icon(
        unicoAnexo
            ? iconeTipoMaterial(materiais.first.tipo)
            : (materiais.any((m) => m.isAnexo)
                  ? Icons.attach_file
                  : Icons.link),
        color: Colors.white70,
      ),
      tooltip: materiais.length == 1
          ? (unicoAnexo ? 'Abrir anexo de estudo' : 'Abrir link de estudo')
          : 'Ver materiais de estudo',
      onPressed: () => _selecionar(context),
    );
  }
}
