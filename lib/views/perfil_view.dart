import 'package:flutter/material.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/controllers/perfil_controller.dart';
import 'package:bizzu_concursos/models/textos_legais.dart';
import 'package:bizzu_concursos/views/esqueci_senha_view.dart';
import 'package:bizzu_concursos/views/widgets/auth_gate.dart';
import 'package:bizzu_concursos/views/notificacoes_view.dart';
import 'package:bizzu_concursos/views/suporte_view.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/views/meu_plano_view.dart';

class PerfilView extends StatefulWidget {
  const PerfilView({super.key});

  @override
  State<PerfilView> createState() => _PerfilViewState();
}

class _PerfilViewState extends State<PerfilView> {
  final PerfilController _controller = PerfilController();

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Color? corDestaque,
  }) {
    final corBase = corDestaque ?? Colors.white;
    final corIcone = corDestaque ?? AppCores.amareloBizzu;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101820),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12, width: 0.5),
      ),
      child: ListTile(
        leading: Icon(icon, color: corIcone),
        title: Text(title, style: TextStyle(color: corBase, fontSize: 16)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(color: Colors.white54)),
        trailing: Icon(Icons.arrow_forward_ios, color: corBase, size: 16),
        onTap: onTap,
      ),
    );
  }

  void _exibirDialogoEditarDados() {
    final TextEditingController nomeController = TextEditingController(
      text: _controller.nomeExibicao,
    );
    bool salvando = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) {
          return AlertDialog(
            backgroundColor: const Color(0xFF101820),
            title: const Text(
              'Editar Dados',
              style: TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeController,
                  style: const TextStyle(color: Colors.white),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Seu Nome',
                    labelStyle: TextStyle(color: Colors.white54),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: AppCores.amareloBizzu),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'O e-mail não pode ser alterado por aqui por questões de segurança.',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              if (!salvando)
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text(
                    'Cancelar',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              salvando
                  ? const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: CircularProgressIndicator(
                        color: AppCores.amareloBizzu,
                      ),
                    )
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppCores.amareloBizzu,
                      ),
                      onPressed: () async {
                        setStateDialog(() => salvando = true);
                        final sucesso = await _controller.atualizarNome(
                          nomeController.text,
                        );
                        if (dialogContext.mounted && mounted) {
                          Navigator.pop(dialogContext);
                          if (sucesso) {
                            setState(() {});
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Nome atualizado!',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                backgroundColor: AppCores.amareloBizzu,
                              ),
                            );
                          }
                        }
                      },
                      child: const Text(
                        'Salvar',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
            ],
          );
        },
      ),
    );
  }

  void _exibirDialogoTextoLongo(String titulo, String texto) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: Text(titulo, style: const TextStyle(color: Colors.white)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              texto,
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Entendi',
              style: TextStyle(
                color: AppCores.amareloBizzu,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _iniciarProcessoExclusao() async {
    final confirmacao1 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: const Text(
          'Apagar Conta?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Tem certeza que deseja apagar a sua conta? Você perderá o seu acesso ao aplicativo.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sim, quero apagar',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirmacao1 != true || !mounted) return;

    final confirmacao2 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF101820),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text(
              'Aviso Final',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: const Text(
          'Esta ação é IRREVERSÍVEL. Serão removidos concursos, assuntos, histórico de estudos, revisões, materiais e notificações associados à conta.\n\nDeseja confirmar a exclusão?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'EXCLUIR DEFINITIVAMENTE',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmacao2 != true || !mounted) return;

    String? senha;
    if (_controller.usaSenha) {
      var senhaDigitada = '';
      senha = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirme sua senha'),
          content: TextField(
            onChanged: (valor) => senhaDigitada = valor,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Senha atual'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, senhaDigitada),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (senha == null || senha.isEmpty || !mounted) return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Colors.redAccent),
      ),
    );

    final erroExclusao = await _controller.excluirConta(senha: senha);

    if (!mounted) return;
    Navigator.pop(context);

    if (erroExclusao == null) {
      await AuthGate.encerrarSessao();
      if (!mounted) return;
      AuthGate.navegarParaRaiz(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conta excluída com sucesso.'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF101820),
          title: const Text(
            'Atenção',
            style: TextStyle(color: AppCores.amareloBizzu),
          ),
          content: Text(
            erroExclusao,
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Entendi',
                style: TextStyle(color: AppCores.amareloBizzu),
              ),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 55,
                    backgroundColor: AppCores.amareloBizzu,
                    child: CircleAvatar(
                      radius: 50,
                      backgroundColor: AppCores.amareloBizzu,
                      child: Text(
                        _controller.inicialAvatar,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _controller.nomeExibicao,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _controller.email,
                    style: const TextStyle(color: Colors.white54, fontSize: 16),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: PlanoController.instance,
              builder: (context, _) {
                final plano = PlanoController.instance;
                return InkWell(
                  onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const MeuPlanoView())),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101820),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: plano.ehPro ? AppCores.amareloBizzu : Colors.white12),
                    ),
                    child: Row(children: [
                      const Icon(Icons.workspace_premium, color: AppCores.amareloBizzu),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Meu Plano', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        Text(plano.ehPro ? 'BIZZU PRO' : 'GRÁTIS',
                          style: const TextStyle(color: AppCores.amareloBizzu, fontSize: 12, fontWeight: FontWeight.bold)),
                        Text(plano.definicaoAtual.descricao,
                          style: const TextStyle(color: Colors.white54, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ])),
                      const Icon(Icons.chevron_right, color: Colors.white54),
                    ]),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            const Text(
              'Gerenciamento da Conta',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildMenuItem(
              icon: Icons.person_outline,
              title: 'Editar Dados',
              onTap: _exibirDialogoEditarDados,
            ),
            _buildMenuItem(
              icon: Icons.lock_outline,
              title: 'Alterar Senha',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const EsqueciSenhaView(
                      tituloPersonalizado: 'Redefinir Senha',
                    ),
                  ),
                );
              },
            ),
            _buildMenuItem(
              icon: Icons.notifications_none,
              title: 'Notificações',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NotificacoesView(),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),

            const Text(
              'Suporte e Sobre',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildMenuItem(
              icon: Icons.support_agent,
              title: 'Ajuda e Suporte',
              subtitle: 'FAQ e chamados com envio de imagens',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SuporteView()),
                );
              },
            ),
            _buildMenuItem(
              icon: Icons.description_outlined,
              title: 'Termos de Uso',
              onTap: () => _exibirDialogoTextoLongo(
                'Termos de Uso',
                TextosLegais.termosDeUso,
              ),
            ),
            _buildMenuItem(
              icon: Icons.privacy_tip_outlined,
              title: 'Política de Privacidade',
              onTap: () => _exibirDialogoTextoLongo(
                'Política de Privacidade',
                TextosLegais.politicaDePrivacidade,
              ),
            ),

            const SizedBox(height: 32),
            _buildMenuItem(
              icon: Icons.delete_forever,
              title: 'Apagar Minha Conta',
              corDestaque: Colors.redAccent,
              onTap: _iniciarProcessoExclusao,
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}
