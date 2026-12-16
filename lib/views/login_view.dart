import 'package:flutter/material.dart';
import 'package:bizzu_concursos/controllers/login_controller.dart';
import 'package:bizzu_concursos/views/widgets/campo_texto_customizado.dart';
import 'package:bizzu_concursos/views/widgets/botao_customizado.dart';
import 'package:bizzu_concursos/views/widgets/botao_rede_social.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/esqueci_senha_view.dart';

class LoginView extends StatefulWidget {
  final LoginController? controller;

  const LoginView({super.key, this.controller});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  late final LoginController _controller =
      widget.controller ?? LoginController();
  bool _isLoading = false;
  bool _ocultarSenha = true;

  Future<void> _executarComLoading(Future<void> Function() acao) async {
    setState(() => _isLoading = true);
    await acao();
    if (mounted) setState(() => _isLoading = false);
  }

  Widget _buildLogo() {
    return Center(
      child: Container(
        width: 180,
        height: 180,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFF02080C),
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color.fromARGB(255, 251, 239, 12),
            width: 1.5,
          ),
        ),
        child: ClipOval(
          child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _buildDivisorSociais() {
    return Row(
      children: [
        const Expanded(child: Divider(color: Colors.grey, thickness: 0.5)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'ou entre com',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
          ),
        ),
        const Expanded(child: Divider(color: Colors.grey, thickness: 0.5)),
      ],
    );
  }

  Widget _buildBotoesSociais(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        BotaoSocial(
          icone: Icons.g_mobiledata,
          corIcone: Colors.red,
          onPressed: () {
            _executarComLoading(() async {
              await _controller.entrarComGoogle(context);
            });
          },
        ),
        const SizedBox(width: 32),
        BotaoSocial(
          icone: Icons.facebook,
          corIcone: Colors.blue.shade800,
          onPressed: () {
            _executarComLoading(() async {
              await _controller.entrarComFacebook(context);
            });
          },
        ),
      ],
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      child: const Center(
        child: CircularProgressIndicator.adaptive(
          valueColor: AlwaysStoppedAnimation<Color>(AppCores.amareloBizzu),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24.0,
                        vertical: 8.0,
                      ),
                      child: Form(
                        key: _controller.formKey,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildLogo(),
                            const SizedBox(height: 35),
                            const Text(
                              'Acesse sua conta',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 32),

                            CampoTextoCustomizado(
                              controller: _controller.emailController,
                              hintText: 'E-mail',
                              icone: Icons.email,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Por favor, informe seu e-mail.';
                                }
                                return null;
                              },
                            ),

                            CampoTextoCustomizado(
                              controller: _controller.senhaController,
                              hintText: 'Senha',
                              icone: Icons.lock,
                              isSenha: _ocultarSenha,
                              paddingBottom: 8,

                              suffixIcon: IconButton(
                                icon: Icon(
                                  _ocultarSenha
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  color: Colors.grey,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _ocultarSenha = !_ocultarSenha;
                                  });
                                },
                              ),

                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Por favor, informe sua senha.';
                                }
                                return null;
                              },
                            ),

                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const EsqueciSenhaView(),
                                    ),
                                  );
                                },
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.all(5),
                                ),
                                child: const Text(
                                  'Esqueceu a senha?',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            BotaoCustomizado(
                              texto: 'Entrar',
                              onPressed: () {
                                _executarComLoading(() async {
                                  await _controller.entrarComEmail(context);
                                });
                              },
                            ),

                            const SizedBox(height: 40),
                            _buildDivisorSociais(),
                            const SizedBox(height: 24),
                            _buildBotoesSociais(context),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          if (_isLoading) _buildLoadingOverlay(),
        ],
      ),
    );
  }
}
