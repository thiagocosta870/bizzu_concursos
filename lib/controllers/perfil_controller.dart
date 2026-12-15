import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:bizzu_concursos/models/repositories/perfil_repository.dart';

class PerfilController {
  final PerfilRepository _repository = PerfilRepository();
  User? get _usuario => FirebaseAuth.instance.currentUser;

  bool get usaSenha =>
      _usuario?.providerData.any(
        (provedor) => provedor.providerId == 'password',
      ) ??
      false;

  String get email => _usuario?.email ?? 'Email não encontrado';

  String get nomeExibicao {
    final nomeOriginal = _usuario?.displayName;
    String nomeCalculado = nomeOriginal ?? email.split('@').first;

    if (nomeCalculado.isNotEmpty) {
      nomeCalculado =
          '${nomeCalculado[0].toUpperCase()}${nomeCalculado.substring(1)}';
    }
    return nomeCalculado;
  }

  String get inicialAvatar {
    final nome = nomeExibicao;
    return nome.isNotEmpty ? nome[0].toUpperCase() : 'U';
  }

  Future<bool> atualizarNome(String novoNome) async {
    final usuario = _usuario;
    if (usuario == null || novoNome.trim().isEmpty) return false;

    try {
      final nomeAnterior = usuario.displayName;
      await usuario.updateDisplayName(novoNome.trim());
      try {
        await _repository.atualizarNome(usuario.uid, novoNome.trim());
      } catch (_) {
        await usuario.updateDisplayName(nomeAnterior);
        rethrow;
      }
      await usuario.reload();
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Erro ao atualizar nome: $e');
      return false;
    }
  }

  Future<String?> _reautenticar(User usuario, String? senha) async {
    if (usaSenha) {
      if (senha == null || senha.isEmpty || usuario.email == null) {
        return 'Informe sua senha para confirmar a exclusão.';
      }
      await usuario.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: usuario.email!, password: senha),
      );
      return null;
    }
    final provedores = usuario.providerData
        .map((item) => item.providerId)
        .toSet();
    if (provedores.contains('google.com')) {
      await GoogleSignIn.instance.initialize();
      final conta = await GoogleSignIn.instance.authenticate();
      final autenticacao = conta.authentication;
      final autorizacao = await conta.authorizationClient.authorizeScopes([
        'email',
      ]);
      await usuario.reauthenticateWithCredential(
        GoogleAuthProvider.credential(
          idToken: autenticacao.idToken,
          accessToken: autorizacao.accessToken,
        ),
      );
      return null;
    }
    if (provedores.contains('facebook.com')) {
      final resultado = await FacebookAuth.instance.login(
        permissions: ['email', 'public_profile'],
      );
      if (resultado.status != LoginStatus.success ||
          resultado.accessToken == null) {
        return 'Reautenticação cancelada. Nenhum dado foi apagado.';
      }
      await usuario.reauthenticateWithCredential(
        FacebookAuthProvider.credential(resultado.accessToken!.tokenString),
      );
      return null;
    }
    return 'Entre novamente na sua conta antes de solicitar a exclusão.';
  }

  Future<String?> excluirConta({String? senha}) async {
    final usuario = _usuario;
    if (usuario == null) return 'Usuário não encontrado.';
    var dadosRemovidos = false;

    try {
      final erroReautenticacao = await _reautenticar(usuario, senha);
      if (erroReautenticacao != null) return erroReautenticacao;
      await _repository.excluirArquivosUsuario(usuario.uid);
      await _repository.excluirDadosUsuario(usuario.uid);
      dadosRemovidos = true;
      await usuario.delete();
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (_) {
        // O token remoto já foi removido com o documento do usuário.
      }
      return null;
    } on FirebaseAuthException catch (e) {
      if (dadosRemovidos) {
        return 'Os dados foram removidos, mas o acesso à conta não pôde ser encerrado. Entre em contato com o suporte.';
      }
      if (e.code == 'requires-recent-login') {
        return 'Entre novamente na sua conta e tente excluir. Nenhum dado foi apagado.';
      }
      return 'Não foi possível confirmar sua identidade. Nenhum dado foi apagado.';
    } catch (e) {
      if (kDebugMode) debugPrint('Falha ao excluir conta: $e');
      return 'Ocorreu um erro inesperado ao tentar excluir a conta.';
    }
  }
}
