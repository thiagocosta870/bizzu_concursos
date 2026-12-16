import 'package:cloud_firestore/cloud_firestore.dart';

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

DateTime? _data(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is Map) {
    final seconds = value['seconds'] ?? value['_seconds'];
    if (seconds is num) {
      return DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round());
    }
  }
  return null;
}

class PlanoRecursosModel {
  final bool importarCatalogoEditais;
  final bool cadastrarComIa;
  final bool timerEstudos;
  final bool revisoes;
  final bool dashboardCompleto;
  final bool materiaisEstudo;
  final bool suportePrioritario;

  const PlanoRecursosModel({
    required this.importarCatalogoEditais,
    required this.cadastrarComIa,
    required this.timerEstudos,
    required this.revisoes,
    required this.dashboardCompleto,
    required this.materiaisEstudo,
    required this.suportePrioritario,
  });

  factory PlanoRecursosModel.fromMap(dynamic dados, PlanoRecursosModel padrao) {
    final map = _map(dados);
    const aliases = {
      'importarCatalogoEditais': 'importarCatalogo',
      'cadastrarComIa': 'cadastrarEditalIa',
      'timerEstudos': 'cronometro',
      'revisoes': 'revisoesEspacadas',
      'materiaisEstudo': 'centralMateriais',
    };
    bool valor(String chave, bool fallback) {
      final atual = map[chave] ?? map[aliases[chave]];
      return atual is bool ? atual : fallback;
    }

    return PlanoRecursosModel(
      importarCatalogoEditais: valor(
        'importarCatalogoEditais',
        padrao.importarCatalogoEditais,
      ),
      cadastrarComIa: valor('cadastrarComIa', padrao.cadastrarComIa),
      timerEstudos: valor('timerEstudos', padrao.timerEstudos),
      revisoes: valor('revisoes', padrao.revisoes),
      dashboardCompleto: valor('dashboardCompleto', padrao.dashboardCompleto),
      materiaisEstudo: valor('materiaisEstudo', padrao.materiaisEstudo),
      suportePrioritario: valor(
        'suportePrioritario',
        padrao.suportePrioritario,
      ),
    );
  }

  bool permite(String recurso) => switch (recurso) {
    'importarCatalogoEditais' => importarCatalogoEditais,
    'cadastrarComIa' => cadastrarComIa,
    'timerEstudos' => timerEstudos,
    'revisoes' => revisoes,
    'dashboardCompleto' => dashboardCompleto,
    'materiaisEstudo' => materiaisEstudo,
    'suportePrioritario' => suportePrioritario,
    _ => false,
  };

  Map<String, bool> get itens => {
    'Importar catálogo oficial': importarCatalogoEditais,
    'Cadastrar edital com IA': cadastrarComIa,
    'Timer de estudos': timerEstudos,
    'Revisões': revisoes,
    'Dashboard completo': dashboardCompleto,
    'Meus Materiais': materiaisEstudo,
    'Suporte prioritário': suportePrioritario,
  };
}

class PlanoLimitesModel {
  final int concursosAtivos;
  final int iaListarCargosDia;
  final int iaExtrairCargoDia;
  final int anexosPorMaterial;

  const PlanoLimitesModel({
    required this.concursosAtivos,
    required this.iaListarCargosDia,
    required this.iaExtrairCargoDia,
    required this.anexosPorMaterial,
  });

  factory PlanoLimitesModel.fromMap(dynamic dados, PlanoLimitesModel padrao) {
    final map = _map(dados);
    int valor(String chave, int fallback) {
      final numero = map[chave];
      if (numero is! int || numero < -1) return fallback;
      if (chave == 'anexosPorMaterial' && (numero < 0 || numero > 4)) {
        return fallback;
      }
      return numero;
    }

    return PlanoLimitesModel(
      concursosAtivos: valor('concursosAtivos', padrao.concursosAtivos),
      iaListarCargosDia: valor('iaListarCargosDia', padrao.iaListarCargosDia),
      iaExtrairCargoDia: valor('iaExtrairCargoDia', padrao.iaExtrairCargoDia),
      anexosPorMaterial: valor('anexosPorMaterial', padrao.anexosPorMaterial),
    );
  }
}

class PlanoDefinicaoModel {
  final String id;
  final String nome;
  final double precoMensal;
  final String descricao;
  final PlanoRecursosModel recursos;
  final PlanoLimitesModel limites;

  const PlanoDefinicaoModel({
    required this.id,
    required this.nome,
    required this.precoMensal,
    required this.descricao,
    required this.recursos,
    required this.limites,
  });

  factory PlanoDefinicaoModel.fromMap(
    String id,
    dynamic dados,
    PlanoDefinicaoModel padrao,
  ) {
    final map = _map(dados);
    final preco = map['precoMensal'];
    return PlanoDefinicaoModel(
      id: id,
      nome: map['nome'] is String && (map['nome'] as String).trim().isNotEmpty
          ? (map['nome'] as String).trim()
          : padrao.nome,
      precoMensal: preco is num && preco.isFinite && preco >= 0
          ? preco.toDouble()
          : padrao.precoMensal,
      descricao: map['descricao'] is String
          ? map['descricao'] as String
          : padrao.descricao,
      recursos: PlanoRecursosModel.fromMap(map['recursos'], padrao.recursos),
      limites: PlanoLimitesModel.fromMap(map['limites'], padrao.limites),
    );
  }
}

class ConfigPlanosModel {
  final PlanoDefinicaoModel free;
  final PlanoDefinicaoModel pro;

  const ConfigPlanosModel({required this.free, required this.pro});

  factory ConfigPlanosModel.padrao() => const ConfigPlanosModel(
    free: PlanoDefinicaoModel(
      id: 'free',
      nome: 'Grátis',
      precoMensal: 0,
      descricao: 'Para começar a organizar seus estudos',
      recursos: PlanoRecursosModel(
        importarCatalogoEditais: true,
        cadastrarComIa: false,
        timerEstudos: true,
        revisoes: true,
        dashboardCompleto: false,
        materiaisEstudo: true,
        suportePrioritario: false,
      ),
      limites: PlanoLimitesModel(
        concursosAtivos: 1,
        iaListarCargosDia: 2,
        iaExtrairCargoDia: 0,
        anexosPorMaterial: 1,
      ),
    ),
    pro: PlanoDefinicaoModel(
      id: 'pro',
      nome: 'Bizzu Pro',
      precoMensal: 29.99,
      descricao: 'Acesso completo para acelerar sua aprovação',
      recursos: PlanoRecursosModel(
        importarCatalogoEditais: true,
        cadastrarComIa: true,
        timerEstudos: true,
        revisoes: true,
        dashboardCompleto: true,
        materiaisEstudo: true,
        suportePrioritario: true,
      ),
      limites: PlanoLimitesModel(
        concursosAtivos: -1,
        iaListarCargosDia: 20,
        iaExtrairCargoDia: 5,
        anexosPorMaterial: 4,
      ),
    ),
  );

  factory ConfigPlanosModel.fromMap(Map<String, dynamic>? dados) {
    final padrao = ConfigPlanosModel.padrao();
    if (dados == null) return padrao;
    final origem = _map(dados['config'] ?? dados['planos']);
    final valores = origem.isEmpty ? dados : origem;
    return ConfigPlanosModel(
      free: PlanoDefinicaoModel.fromMap(
        'free',
        valores['free'] ?? valores['gratis'],
        padrao.free,
      ),
      pro: PlanoDefinicaoModel.fromMap('pro', valores['pro'], padrao.pro),
    );
  }
}

class EstadoPlanoUsuarioModel {
  final String planoEfetivo;
  final bool ehPro;
  final bool expirado;
  final DateTime? planoExpiraEm;
  final String? planoOrigem;
  final PlanoDefinicaoModel definicaoAtual;
  final ConfigPlanosModel configPlanos;

  const EstadoPlanoUsuarioModel({
    required this.planoEfetivo,
    required this.ehPro,
    required this.expirado,
    required this.planoExpiraEm,
    required this.planoOrigem,
    required this.definicaoAtual,
    required this.configPlanos,
  });

  factory EstadoPlanoUsuarioModel.resolver(
    Map<String, dynamic>? usuario,
    ConfigPlanosModel config, {
    DateTime? agora,
  }) {
    final dados = usuario ?? const <String, dynamic>{};
    final vencimento = _data(dados['planoExpiraEm']);
    final dataAtual = agora ?? DateTime.now();
    final solicitadoPro = dados['plano'] == 'pro';
    final expirado =
        solicitadoPro && vencimento != null && !vencimento.isAfter(dataAtual);
    final dataInvalida = dados['planoExpiraEm'] != null && vencimento == null;
    final ehPro =
        solicitadoPro &&
        dados['planoStatus'] == 'ativo' &&
        !expirado &&
        !dataInvalida;
    return EstadoPlanoUsuarioModel(
      planoEfetivo: ehPro ? 'pro' : 'free',
      ehPro: ehPro,
      expirado: expirado,
      planoExpiraEm: vencimento,
      planoOrigem: dados['planoOrigem'] is String
          ? dados['planoOrigem'] as String
          : null,
      definicaoAtual: ehPro ? config.pro : config.free,
      configPlanos: config,
    );
  }
}
