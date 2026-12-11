import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bizzu_concursos/views/bem_vindo_view.dart';

void main() {
  testWidgets('Tela de boas-vindas exibe as opções de acesso', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BemVindoView()));
    expect(find.text('Bem-vindo ao\nBizzu Concursos'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Cadastrar'), findsOneWidget);
  });
}
