import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/bem_vindo_view.dart';
import 'package:bizzu_concursos/views/home_view.dart';
import 'package:bizzu_concursos/views/widgets/aceite_termos_gate.dart';

class AuthGate extends StatelessWidget {
  final Stream<User?>? authStream;
  final User? Function()? currentUser;
  final Widget Function(BuildContext context, User user)? authenticatedBuilder;
  final WidgetBuilder? unauthenticatedBuilder;
  final Future<void> Function()? aoSair;

  const AuthGate({
    super.key,
    this.authStream,
    this.currentUser,
    this.authenticatedBuilder,
    this.unauthenticatedBuilder,
    this.aoSair,
  });

  static Future<void> encerrarSessao() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  static void navegarParaRaiz(BuildContext context, {Widget? gate}) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => gate ?? const AuthGate()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuarioInicial = (currentUser ?? () => FirebaseAuth.instance.currentUser)();
    final stream = authStream ?? FirebaseAuth.instance.authStateChanges();

    return StreamBuilder<User?>(
      stream: stream,
      initialData: usuarioInicial,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) {
          return const Scaffold(
            backgroundColor: Color(0xFF02080C),
            body: Center(
              child: CircularProgressIndicator(color: AppCores.amareloBizzu),
            ),
          );
        }

        final usuario = snapshot.data;
        if (usuario != null) {
          if (authenticatedBuilder != null) {
            return authenticatedBuilder!(context, usuario);
          }

          final criadoEm = usuario.metadata.creationTime;
          final contaSocialNova =
              criadoEm != null &&
              DateTime.now().difference(criadoEm) <
                  const Duration(minutes: 10) &&
              usuario.providerData.any(
                (provedor) =>
                    provedor.providerId == 'google.com' ||
                    provedor.providerId == 'facebook.com',
              );

          return AceiteTermosGate(
            key: ValueKey(usuario.uid),
            uid: usuario.uid,
            contaSocialNova: contaSocialNova,
            aoSair: aoSair ?? encerrarSessao,
            child: const HomeView(),
          );
        }

        return unauthenticatedBuilder?.call(context) ?? const BemVindoView();
      },
    );
  }
}
