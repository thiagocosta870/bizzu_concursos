import 'package:flutter/material.dart';
import 'package:bizzu_concursos/models/textos_legais.dart';

class AceiteTermosDialog extends StatefulWidget {
  final bool contaSocialNova;

  const AceiteTermosDialog({super.key, required this.contaSocialNova});

  static Future<bool> solicitar(
    BuildContext context, {
    required bool contaSocialNova,
  }) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => AceiteTermosDialog(contaSocialNova: contaSocialNova),
        ) ??
        false;
  }

  @override
  State<AceiteTermosDialog> createState() => _AceiteTermosDialogState();
}

class _AceiteTermosDialogState extends State<AceiteTermosDialog> {
  bool _aceitou = false;

  Future<void> _abrirTexto(String titulo, String texto) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: SingleChildScrollView(child: Text(texto)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: AlertDialog(
      title: const Text('Termos de Uso e Privacidade'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.contaSocialNova
                  ? 'Para concluir seu acesso, leia e aceite os Termos de Uso e a Política de Privacidade.'
                  : 'Atualizamos nossos Termos de Uso e Política de Privacidade — sua conta e seus dados continuam salvos; confirme o aceite para continuar.',
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () =>
                  _abrirTexto('Termos de Uso', TextosLegais.termosDeUso),
              child: const Text('Ler Termos de Uso'),
            ),
            TextButton(
              onPressed: () => _abrirTexto(
                'Política de Privacidade',
                TextosLegais.politicaDePrivacidade,
              ),
              child: const Text('Ler Política de Privacidade'),
            ),
            CheckboxListTile(
              value: _aceitou,
              onChanged: (valor) => setState(() => _aceitou = valor ?? false),
              title: const Text(
                'Li e aceito os Termos de Uso e estou ciente da Política de Privacidade.',
              ),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar / Sair'),
        ),
        FilledButton(
          onPressed: _aceitou ? () => Navigator.pop(context, true) : null,
          child: const Text('Aceitar e continuar'),
        ),
      ],
    ),
  );
}
