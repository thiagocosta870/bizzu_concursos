import 'dart:async';
import 'package:bizzu_concursos/controllers/login_controller.dart';
import 'package:bizzu_concursos/models/repositories/cadastro_repository.dart';
import 'package:bizzu_concursos/views/bem_vindo_view.dart';
import 'package:bizzu_concursos/views/login_view.dart';
import 'package:bizzu_concursos/views/widgets/aceite_termos_gate.dart';
import 'package:bizzu_concursos/views/widgets/auth_gate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _UsuarioFalso extends Fake implements User {
  @override
  final String uid;

  _UsuarioFalso(this.uid);
}

class _CadastroRepoFalso extends Fake implements CadastroRepository {
  bool aceito;
  _CadastroRepoFalso({this.aceito = false});

  @override
  Future<bool> possuiAceite(String uid) async => aceito;

  @override
  Future<void> registrarAceite(String uid) async {
    aceito = true;
  }
}

void main() {
  testWidgets(
    'login com Google a partir de BemVindoView -> LoginView chega na tela autenticada e não volta para BemVindoView mesmo sem aceite prévio',
    (tester) async {
      final authController = StreamController<User?>.broadcast();
      addTearDown(authController.close);

      User? usuarioAtual;
      var deslogou = false;
      final repo = _CadastroRepoFalso(aceito: false);

      Stream<User?> streamComEstadoInicial() async* {
        yield usuarioAtual;
        yield* authController.stream;
      }

      Widget construirGate() {
        return AuthGate(
          authStream: streamComEstadoInicial(),
          currentUser: () => usuarioAtual,
          unauthenticatedBuilder: (_) => BemVindoView(
            loginBuilder: (_) => LoginView(
              controller: LoginController(
                autenticarGoogle: () async {
                  // Simula signInWithCredential disparando authStateChanges antes
                  // de LoginController concluir a navegação pós-login.
                  usuarioAtual = _UsuarioFalso('uid-google-1');
                  authController.add(usuarioAtual);
                },
                possuiUsuarioAutenticado: () => usuarioAtual != null,
                navegarPosLogin: (ctx) =>
                    AuthGate.navegarParaRaiz(ctx, gate: construirGate()),
              ),
            ),
          ),
          authenticatedBuilder: (context, user) => AceiteTermosGate(
            key: ValueKey(user.uid),
            uid: user.uid,
            contaSocialNova: true,
            repository: repo,
            aoSair: () async {
              deslogou = true;
              usuarioAtual = null;
              authController.add(null);
            },
            child: const Scaffold(body: Center(child: Text('Home autenticada'))),
          ),
        );
      }

      await tester.pumpWidget(MaterialApp(home: construirGate()));
      await tester.pumpAndSettle();

      expect(find.text('Bem-vindo ao\nBizzu Concursos'), findsOneWidget);

      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
      expect(find.text('Acesse sua conta'), findsOneWidget);

      final botaoGoogle = find.byIcon(Icons.g_mobiledata);
      await tester.ensureVisible(botaoGoogle);
      await tester.tap(botaoGoogle);
      await tester.pumpAndSettle();

      // Não pode ter deslogado nem voltado para BemVindoView.
      expect(deslogou, isFalse);
      expect(find.text('Bem-vindo ao\nBizzu Concursos'), findsNothing);
      // Como não havia aceite prévio, o modal de termos deve aparecer normalmente.
      expect(find.text('Termos de Uso e Privacidade'), findsOneWidget);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aceitar e continuar'));
      await tester.pumpAndSettle();

      expect(find.text('Home autenticada'), findsOneWidget);
      expect(find.text('Bem-vindo ao\nBizzu Concursos'), findsNothing);
    },
  );

  testWidgets('ciclo logout -> AuthGate -> novo login entra novamente na Home', (
    tester,
  ) async {
    final authController = StreamController<User?>.broadcast();
    addTearDown(authController.close);

    User? usuarioAtual = _UsuarioFalso('uid-1');
    final repo = _CadastroRepoFalso(aceito: true);

    Stream<User?> streamComEstadoInicial() async* {
      yield usuarioAtual;
      yield* authController.stream;
    }

    Widget construirGate() {
      return AuthGate(
        authStream: streamComEstadoInicial(),
        currentUser: () => usuarioAtual,
        unauthenticatedBuilder: (_) => BemVindoView(
          loginBuilder: (_) => LoginView(
            controller: LoginController(
              autenticarGoogle: () async {
                usuarioAtual = _UsuarioFalso('uid-2');
                authController.add(usuarioAtual);
              },
              possuiUsuarioAutenticado: () => usuarioAtual != null,
              navegarPosLogin: (ctx) =>
                  AuthGate.navegarParaRaiz(ctx, gate: construirGate()),
            ),
          ),
        ),
        authenticatedBuilder: (context, user) => AceiteTermosGate(
          key: ValueKey(user.uid),
          uid: user.uid,
          contaSocialNova: false,
          repository: repo,
          aoSair: () async {
            usuarioAtual = null;
            authController.add(null);
          },
          child: Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Home ${user.uid}'),
                  ElevatedButton(
                    onPressed: () {
                      usuarioAtual = null;
                      authController.add(null);
                      AuthGate.navegarParaRaiz(context, gate: construirGate());
                    },
                    child: const Text('Sair'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(MaterialApp(home: construirGate()));
    await tester.pumpAndSettle();
    expect(find.text('Home uid-1'), findsOneWidget);

    // Logout volta para AuthGate -> BemVindoView.
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    expect(find.text('Bem-vindo ao\nBizzu Concursos'), findsOneWidget);

    // Novo login com outra conta Google entra normalmente na Home.
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    final botaoGoogle = find.byIcon(Icons.g_mobiledata);
    await tester.ensureVisible(botaoGoogle);
    await tester.tap(botaoGoogle);
    await tester.pumpAndSettle();

    expect(find.text('Home uid-2'), findsOneWidget);
    expect(find.text('Bem-vindo ao\nBizzu Concursos'), findsNothing);
  });
}
