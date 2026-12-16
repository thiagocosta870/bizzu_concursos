import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:bizzu_concursos/views/widgets/auth_gate.dart';
import 'package:bizzu_concursos/views/widgets/card_concurso.dart';
import 'package:bizzu_concursos/views/cadastrar_concurso_view.dart';
import 'package:bizzu_concursos/controllers/home_controller.dart';
import 'package:bizzu_concursos/theme/appCores.dart';
import 'package:bizzu_concursos/views/detalhes_concurso_view.dart';
import 'package:bizzu_concursos/views/revisoes_view.dart';
import 'package:bizzu_concursos/views/dashboard_view.dart';
import 'package:bizzu_concursos/views/perfil_view.dart';
import 'package:bizzu_concursos/views/materiais_estudo_view.dart';
import 'package:bizzu_concursos/services/push_notification_service.dart';
import 'package:bizzu_concursos/controllers/plano_controller.dart';
import 'package:bizzu_concursos/views/widgets/upgrade_pro_bottom_sheet.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _indiceAtual = 0;
  final usuario = FirebaseAuth.instance.currentUser;
  final HomeController _homeController = HomeController();
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    PushNotificationService().inicializar();
    _carregarConcursos();
  }

  Future<void> _carregarConcursos() async {
    if (usuario?.uid != null) {
      setState(() => _carregando = true);
      await _homeController.carregarConcursos(usuario!.uid);
      if (mounted) {
        setState(() => _carregando = false);
      }
    }
  }

  Future<void> _abrirCadastroConcurso() async {
    final plano = PlanoController.instance;
    if (!plano.podeCriarNovoConcurso(_homeController.meusConcursos.length)) {
      await UpgradeProBottomSheet.exibir(context,
        tituloRecurso: 'Limite de concursos',
        descricaoBloqueio: 'Seu plano ${plano.nomePlanoAtual} permite até ${plano.definicaoAtual.limites.concursosAtivos} concurso(s) ativo(s).');
      return;
    }
    final atualizou = await Navigator.push(context,
      MaterialPageRoute(builder: (_) => const CadastrarConcursoView()));
    if (atualizou == true && mounted) _carregarConcursos();
  }

  Future<bool?> _exibirDialogoConfirmacao({
    required String titulo,
    required String subtitulo,
    required String textoBotaoConfirmar,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        backgroundColor: AppCores.fundoPrimario,
        title: Text(titulo, style: const TextStyle(color: Colors.white)),
        content: Text(subtitulo, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              textoBotaoConfirmar,
              style: const TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deslogar() async {
    final confirmar = await _exibirDialogoConfirmacao(
      titulo: 'Sair do App?',
      subtitulo: 'Tem certeza que deseja desconectar sua conta?',
      textoBotaoConfirmar: 'Sair',
    );

    if (confirmar == true) {
      try {
        await PushNotificationService().desvincularToken();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível desvincular as notificações. Tente sair novamente.',
            ),
          ),
        );
        return;
      }
      await AuthGate.encerrarSessao();
      if (!mounted) return;

      AuthGate.navegarParaRaiz(context);
    }
  }

  Widget _buildAbaInicio() {
    String nomeExibicao = usuario?.email?.split('@').first ?? 'Estudante';
    nomeExibicao = nomeExibicao.isNotEmpty
        ? '${nomeExibicao[0].toUpperCase()}${nomeExibicao.substring(1)}'
        : nomeExibicao;

    final concursos = _homeController.meusConcursos;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20.0),
        children: [
          Text(
            'Olá, $nomeExibicao!',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF415A77),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF415A77), width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total de concursos cadastrados',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Text(
                  '${concursos.length}',
                  style: const TextStyle(
                    color: AppCores.amareloBizzu,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          const Text(
            'Meus Concursos',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          if (_carregando)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32.0),
                child: CircularProgressIndicator.adaptive(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppCores.amareloBizzu,
                  ),
                ),
              ),
            )
          else if (concursos.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40.0),
              child: Column(
                children: [
                  Icon(Icons.assignment_add, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Você ainda não possui concursos.',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Clique em "Cadastrar concurso" para começar!',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ...concursos.map(
              (concurso) => CardConcurso(
                nome: concurso.nome,
                data: concurso.dataProva,
                cargo: concurso.cargo,
                onEditar: () async {
                  final atualizou = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          CadastrarConcursoView(concursoParaEditar: concurso),
                    ),
                  );
                  if (atualizou == true) _carregarConcursos();
                },
                onExcluir: () async {
                  final confirmar = await _exibirDialogoConfirmacao(
                    titulo: 'Excluir Concurso?',
                    subtitulo: 'Esta ação não pode ser desfeita.',
                    textoBotaoConfirmar: 'Excluir',
                  );

                  if (confirmar == true && usuario != null) {
                    setState(() => _carregando = true);
                    await _homeController.excluirConcurso(
                      usuario!.uid,
                      concurso.id!,
                    );
                    _carregarConcursos();
                  }
                },
                onAbrir: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          DetalhesConcursoView(concurso: concurso),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_indiceAtual != 0) {
          setState(() {
            _indiceAtual = 0;
          });
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF02080C),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 90,
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          title: Image.asset(
            'assets/images/logo_horizontal.png',
            height: 120,
            width: 160,
            fit: BoxFit.contain,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.redAccent),
              onPressed: _deslogar,
              tooltip: 'Sair da conta',
            ),
          ],
        ),

        body: IndexedStack(
          index: _indiceAtual,
          children: [
            _buildAbaInicio(),
            const DashboardView(),
            const RevisoesView(),
            const MateriaisEstudoView(isTab: true),
            const PerfilView(),
          ],
        ),

        floatingActionButton: _indiceAtual == 0
            ? ListenableBuilder(
                listenable: PlanoController.instance,
                builder: (context, _) => FloatingActionButton.extended(
                onPressed: _abrirCadastroConcurso,
                backgroundColor: AppCores.amareloBizzu,
                icon: const Icon(Icons.add, color: Colors.black),
                label: const Text(
                  'Cadastrar concurso',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ))
            : null,
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF02080C),
            border: Border(top: BorderSide(color: Colors.white24, width: 0.5)),
          ),
          child: SafeArea(
            top: false,
            child: BottomNavigationBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              selectedItemColor: AppCores.amareloBizzu,
              unselectedItemColor: Colors.grey,
              currentIndex: _indiceAtual,
              type: BottomNavigationBarType.fixed,
              selectedFontSize: 11,
              unselectedFontSize: 11,
              onTap: (indice) {
                setState(() {
                  _indiceAtual = indice;
                });
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home),
                  label: 'Início',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart),
                  label: 'Dashboard',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.history_edu),
                  label: 'Revisões',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.bookmarks_outlined),
                  label: 'Materiais',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person),
                  label: 'Perfil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
