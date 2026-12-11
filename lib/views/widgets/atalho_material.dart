import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/material_estudo_controller.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/theme/appCores.dart';

Future<void> abrirMaterialComConfirmacao(
  BuildContext context,
  MaterialEstudoController controller,
  MaterialEstudoModel material,
) async {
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
      backgroundColor: const Color(0xFF101820),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Links deste assunto',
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
                  return ListTile(
                    leading: const Icon(
                      Icons.link,
                      color: AppCores.amareloBizzu,
                    ),
                    title: Text(
                      item.titulo,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      Uri.tryParse(item.url)?.host ?? item.url,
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
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.link, color: Colors.white70),
    tooltip: materiais.length == 1
        ? 'Abrir link de estudo'
        : 'Ver links de estudo',
    onPressed: () => _selecionar(context),
  );
}
