import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import '../models/usuario_model.dart';
import '../views/login_view.dart';
import '../views/home_view.dart';
import '../models/repositories/cadastro_repository.dart';
import '../utils/i_alerta_servico.dart';
import '../utils/alerta_snackbar.dart';
import '../strategies/auth_strategy.dart';

class CadastroController {
  final formKey = GlobalKey<FormState>();

  final nomeController = TextEditingController();
  final emailController = TextEditingController();
  final senhaController = TextEditingController();

  final CadastroRepository _repository;
  final IAlertaServico _alertaServico;

  CadastroController({
    CadastroRepository? repository,
    IAlertaServico? alertaServico,
  }) : _repository = repository ?? CadastroRepository(),
       _alertaServico = alertaServico ?? AlertaSnackBar();

  void _mostrarAlertaVisual(
    BuildContext context,
    String mensagem,
    Color corFundo,
  ) {
    bool isErro = corFundo == Colors.red;
    _alertaServico.exibir(context, mensagem, isErro: isErro);
  }

  Future<void> finalizarCadastro(
    BuildContext context, {
    required bool aceitouTermos,
  }) async {
    if (!aceitouTermos) {
      _mostrarAlertaVisual(
        context,
        'Aceite os Termos de Uso para continuar.',
        Colors.red,
      );
      return;
    }
    if (formKey.currentState!.validate()) {
      try {
        final novoUsuario = UsuarioModel(
          nome: nomeController.text.trim(),
          email: emailController.text.trim(),
          senha: senhaController.text.trim(),
        );

        await _repository.cadastrarUsuarioComEmail(novoUsuario);

        try {
          await FirebaseAnalytics.instance.logEvent(
            name: 'sign_up',
            parameters: {'metodo': 'Email'},
          );
        } catch (_) {}

        if (!context.mounted) return;

        nomeController.clear();
        emailController.clear();
        senhaController.clear();

        _mostrarAlertaVisual(
          context,
          'Cadastro realizado com sucesso! Faça login para continuar.',
          Colors.green,
        );

        await FirebaseAuth.instance.signOut();

        if (!context.mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginView()),
        );
      } on FirebaseAuthException catch (e) {
        String mensagem = 'Não foi possível realizar o cadastro.';

        if (e.code == 'weak-password') {
          mensagem =
              'A senha fornecida é muito fraca. Use pelo menos 6 caracteres.';
        } else if (e.code == 'email-already-in-use') {
          mensagem = 'Já existe uma conta cadastrada com este e-mail.';
        } else if (e.code == 'invalid-email') {
          mensagem = 'O formato do e-mail é inválido.';
        }

        _mostrarAlertaVisual(context, mensagem, Colors.red);
      } catch (_) {
        _mostrarAlertaVisual(
          context,
          'Ocorreu um erro inesperado. Verifique sua conexão e tente novamente.',
          Colors.red,
        );
      }
    }
  }

  Future<void> autenticarComRedeSocial(
    BuildContext context,
    AuthStrategy estrategia, {
    required bool aceitouTermos,
  }) async {
    if (!aceitouTermos) {
      _mostrarAlertaVisual(
        context,
        'Aceite os Termos de Uso para continuar.',
        Colors.red,
      );
      return;
    }
    try {
      UserCredential userCredential = await estrategia.autenticar();
      final usuario = userCredential.user;
      if (usuario == null) throw StateError('Usuário não autenticado.');

      await _repository.salvarUsuarioNoFirestore(
        usuario.uid,
        usuario.displayName ?? 'Usuário',
        usuario.email ?? '',
      );

      try {
        await FirebaseAnalytics.instance.logEvent(
          name: 'login_rede_social',
          parameters: {'metodo': estrategia.nomeProvedor},
        );
      } catch (_) {}

      if (!context.mounted) return;
      _mostrarAlertaVisual(
        context,
        'Conta ${estrategia.nomeProvedor} conectada com sucesso!',
        Colors.green,
      );

      if (!context.mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeView()),
      );
    } catch (_) {
      await FirebaseAuth.instance.signOut();
      if (!context.mounted) return;
      _mostrarAlertaVisual(
        context,
        'Não foi possível conectar a conta social.',
        Colors.red,
      );
    }
  }

  void dispose() {
    nomeController.dispose();
    emailController.dispose();
    senhaController.dispose();
  }
}
