import 'package:bizzu_concursos/models/repositories/cadastro_repository.dart';
import 'package:bizzu_concursos/models/textos_legais.dart';
import 'package:bizzu_concursos/views/widgets/aceite_termos_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _RepositorioFalso extends Fake implements CadastroRepository {
  bool aceito;
  int gravacoes = 0;

  _RepositorioFalso(this.aceito);

  @override
  Future<bool> possuiAceite(String uid) async => aceito;

  @override
  Future<void> registrarAceite(String uid) async {
    gravacoes++;
    aceito = true;
  }
}

void main() {
  test('aceite exige data e versão atual, inclusive em documento legado', () {
    expect(CadastroRepository.aceiteAtual(null), isFalse);
    expect(CadastroRepository.aceiteAtual({'nome': 'Antigo'}), isFalse);
    expect(
      CadastroRepository.aceiteAtual({
        'termosAceitosEm': DateTime(2025),
        'versaoPolitica': 'anterior',
      }),
      isFalse,
    );
    expect(
      CadastroRepository.aceiteAtual({
        'termosAceitosEm': DateTime(2026),
        'versaoPolitica': TextosLegais.versaoPolitica,
      }),
      isTrue,
    );
  });

  testWidgets('sessão antiga pede aceite e só libera Home após confirmar', (
    tester,
  ) async {
    final repository = _RepositorioFalso(false);
    await tester.pumpWidget(
      MaterialApp(
        home: AceiteTermosGate(
          uid: 'usuario-1',
          contaSocialNova: false,
          aoSair: () async {},
          repository: repository,
          child: const Scaffold(body: Text('Home liberada')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('sua conta e seus dados continuam salvos'),
      findsOneWidget,
    );
    expect(find.text('Home liberada'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Aceitar e continuar'),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Ler Política de Privacidade'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lei nº 13.709/2018'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceitar e continuar'));
    await tester.pumpAndSettle();

    expect(repository.gravacoes, 1);
    expect(find.text('Home liberada'), findsOneWidget);
  });

  testWidgets('conta social nova pode recusar sem liberar acesso', (
    tester,
  ) async {
    final repository = _RepositorioFalso(false);
    var saiu = false;
    await tester.pumpWidget(
      MaterialApp(
        home: AceiteTermosGate(
          uid: 'usuario-2',
          contaSocialNova: true,
          aoSair: () async {
            saiu = true;
          },
          repository: repository,
          child: const Scaffold(body: Text('Home liberada')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Para concluir seu acesso'), findsOneWidget);
    await tester.tap(find.text('Cancelar / Sair'));
    await tester.pumpAndSettle();
    expect(saiu, isTrue);
    expect(repository.gravacoes, 0);
    expect(find.text('Home liberada'), findsNothing);
  });

  testWidgets('aceite atual libera sessão salva sem abrir modal', (
    tester,
  ) async {
    final repository = _RepositorioFalso(true);
    await tester.pumpWidget(
      MaterialApp(
        home: AceiteTermosGate(
          uid: 'usuario-3',
          contaSocialNova: false,
          aoSair: () async {},
          repository: repository,
          child: const Scaffold(body: Text('Home liberada')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Home liberada'), findsOneWidget);
    expect(find.text('Aceitar e continuar'), findsNothing);
    expect(repository.gravacoes, 0);
  });
}
