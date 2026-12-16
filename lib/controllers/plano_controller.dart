import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:bizzu_concursos/models/plano_model.dart';
import 'package:bizzu_concursos/models/repositories/plano_repository.dart';

class PlanoController extends ChangeNotifier {
  static final PlanoController instance = PlanoController();

  final PlanoRepository _repository;
  StreamSubscription<ConfigPlanosModel>? _configSubscription;
  StreamSubscription<Map<String, dynamic>>? _usuarioSubscription;
  StreamSubscription<User?>? _authSubscription;
  Timer? _expiracaoTimer;
  String? _uid;
  Map<String, dynamic> _dadosUsuario = {};
  ConfigPlanosModel _config = ConfigPlanosModel.padrao();
  late EstadoPlanoUsuarioModel _estado = EstadoPlanoUsuarioModel.resolver(
    null,
    _config,
  );

  PlanoController({PlanoRepository? repository})
    : _repository = repository ?? PlanoRepository();

  EstadoPlanoUsuarioModel get estado => _estado;
  bool get ehPro => _estado.ehPro;
  bool get temUsuario => _uid != null;
  String get nomePlanoAtual => definicaoAtual.nome;
  String get precoProFormatado =>
      'R\$ ${_config.pro.precoMensal.toStringAsFixed(2).replaceAll('.', ',')}/mês';
  DateTime? get planoExpiraEm => _estado.planoExpiraEm;
  PlanoDefinicaoModel get definicaoAtual => _estado.definicaoAtual;
  ConfigPlanosModel get configPlanos => _config;
  int get limiteAnexosMaterial => definicaoAtual.limites.anexosPorMaterial;
  int get limiteIaExtrairDia => definicaoAtual.limites.iaExtrairCargoDia;
  int get limiteIaListarDia => definicaoAtual.limites.iaListarCargosDia;

  bool podeUsar(String recurso) => definicaoAtual.recursos.permite(recurso);
  bool podeCriarNovoConcurso(int quantidadeAtual) =>
      definicaoAtual.limites.concursosAtivos == -1 ||
      quantidadeAtual < definicaoAtual.limites.concursosAtivos;

  void iniciarAutenticacao({FirebaseAuth? auth}) {
    if (_authSubscription != null) return;
    final servico = auth ?? FirebaseAuth.instance;
    vincularUsuario(servico.currentUser?.uid);
    _authSubscription = servico.authStateChanges().listen(
      (user) => vincularUsuario(user?.uid),
      onError: (_) => vincularUsuario(null),
    );
  }

  void vincularUsuario(String? uid) {
    if (_uid == uid) return;
    _uid = uid;
    _configSubscription?.cancel();
    _usuarioSubscription?.cancel();
    _expiracaoTimer?.cancel();
    _dadosUsuario = {};
    _config = ConfigPlanosModel.padrao();
    _recalcular();
    if (uid == null) return;
    _configSubscription = _repository.observarConfigPlanos().listen((config) {
      if (_uid != uid) return;
      _config = config;
      _recalcular();
    });
    _usuarioSubscription = _repository.observarDadosPlanoUsuario(uid).listen((
      dados,
    ) {
      if (_uid != uid) return;
      _dadosUsuario = dados;
      _recalcular();
    });
  }

  void _recalcular() {
    _expiracaoTimer?.cancel();
    _estado = EstadoPlanoUsuarioModel.resolver(_dadosUsuario, _config);
    final venceEm = _estado.planoExpiraEm;
    if (_estado.ehPro && venceEm != null) {
      final espera = venceEm.difference(DateTime.now());
      if (espera > Duration.zero) _expiracaoTimer = Timer(espera, _recalcular);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _configSubscription?.cancel();
    _usuarioSubscription?.cancel();
    _expiracaoTimer?.cancel();
    super.dispose();
  }
}
