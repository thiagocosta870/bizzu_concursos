class SuporteAnexoModel {
  final String url;
  final String storagePath;
  final String nomeArquivo;
  final String mimeType;
  final int tamanhoBytes;

  const SuporteAnexoModel({
    required this.url,
    required this.storagePath,
    required this.nomeArquivo,
    required this.mimeType,
    required this.tamanhoBytes,
  });

  factory SuporteAnexoModel.fromJson(Map<String, dynamic> json) {
    String texto(String chave) => json[chave]?.toString().trim() ?? '';
    final tam = json['tamanhoBytes'];
    final tamanho = tam is num
        ? tam.toInt()
        : int.tryParse(tam?.toString() ?? '') ?? 0;
    return SuporteAnexoModel(
      url: texto('url'),
      storagePath: texto('storagePath'),
      nomeArquivo: texto('nomeArquivo'),
      mimeType: texto('mimeType'),
      tamanhoBytes: tamanho >= 0 ? tamanho : 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'url': url,
    'storagePath': storagePath,
    'nomeArquivo': nomeArquivo,
    'mimeType': mimeType,
    'tamanhoBytes': tamanhoBytes,
  };
}

class SuporteMensagemModel {
  final String id;
  final String autor;
  final String autorNome;
  final String texto;
  final DateTime? criadoEm;
  final List<SuporteAnexoModel> anexos;

  const SuporteMensagemModel({
    required this.id,
    required this.autor,
    required this.autorNome,
    required this.texto,
    this.criadoEm,
    this.anexos = const [],
  });

  bool get isSuporte {
    final a = autor.toLowerCase();
    return a == 'suporte' || a == 'admin' || a == 'equipe' || a == 'staff';
  }

  factory SuporteMensagemModel.fromJson(Map<String, dynamic> json) {
    String textoCampo(String chave) => json[chave]?.toString().trim() ?? '';
    final anexosLista = <SuporteAnexoModel>[];
    final rawAnexos = json['anexos'];
    if (rawAnexos is List) {
      for (final item in rawAnexos) {
        if (item is Map) {
          final parsed = SuporteAnexoModel.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (parsed.url.isNotEmpty || parsed.storagePath.isNotEmpty) {
            anexosLista.add(parsed);
          }
        }
      }
    }

    final corpo = textoCampo('texto').isNotEmpty
        ? textoCampo('texto')
        : textoCampo('mensagem');

    return SuporteMensagemModel(
      id: textoCampo('id'),
      autor: textoCampo('autor').isEmpty ? 'usuario' : textoCampo('autor'),
      autorNome: textoCampo('autorNome'),
      texto: corpo,
      criadoEm: SuporteChamadoModel.parseData(json['criadoEm']),
      anexos: anexosLista,
    );
  }

  Map<String, dynamic> toJson() => {
    if (id.isNotEmpty) 'id': id,
    'autor': autor,
    if (autorNome.isNotEmpty) 'autorNome': autorNome,
    'texto': texto,
    if (criadoEm != null) 'criadoEm': criadoEm!.toIso8601String(),
    'anexos': anexos.map((a) => a.toJson()).toList(),
  };
}

class SuporteChamadoModel {
  static const Map<String, String> rotulosCategoria = {
    'duvida': 'Dúvida',
    'bug': 'Erro / Bug',
    'sugestao': 'Sugestão',
    'edital': 'Edital / IA',
    'privacidade': 'Privacidade / LGPD',
  };

  static const Map<String, String> rotulosStatus = {
    'aberto': 'Aberto',
    'respondido': 'Respondido',
    'resolvido': 'Resolvido',
  };

  final String id;
  final String categoria;
  final String assunto;
  final String status;
  final bool naoLidoUsuario;
  final int totalAnexos;
  final String ultimaMensagem;
  final DateTime? criadoEm;
  final DateTime? atualizadoEm;
  final List<SuporteMensagemModel> mensagens;

  const SuporteChamadoModel({
    required this.id,
    required this.categoria,
    required this.assunto,
    required this.status,
    this.naoLidoUsuario = false,
    this.totalAnexos = 0,
    this.ultimaMensagem = '',
    this.criadoEm,
    this.atualizadoEm,
    this.mensagens = const [],
  });

  String get categoriaLabel => rotulosCategoria[categoria] ?? 'Dúvida';
  String get statusLabel => rotulosStatus[status] ?? 'Aberto';
  bool get isResolvido => status == 'resolvido';

  static DateTime? parseData(dynamic valor) {
    if (valor == null) return null;
    if (valor is DateTime) return valor;
    if (valor is num) {
      final n = valor.toInt();
      if (n <= 0) return null;
      // Aceita epoch em segundos ou milissegundos.
      return DateTime.fromMillisecondsSinceEpoch(n < 10000000000 ? n * 1000 : n);
    }
    if (valor is String) {
      final limpo = valor.trim();
      if (limpo.isEmpty) return null;
      return DateTime.tryParse(limpo)?.toLocal();
    }
    if (valor is Map) {
      final segundos = valor['_seconds'] ?? valor['seconds'];
      if (segundos is num) {
        return DateTime.fromMillisecondsSinceEpoch(
          segundos.toInt() * 1000,
        ).toLocal();
      }
    }
    return null;
  }

  factory SuporteChamadoModel.fromJson(Map<String, dynamic> json) {
    // Suporta tanto `{id, assunto, ...}` quanto `{chamado: {...}, mensagens: [...]}`.
    final base = json['chamado'] is Map
        ? Map<String, dynamic>.from(json['chamado'] as Map)
        : json;

    String texto(String chave) => base[chave]?.toString().trim() ?? '';

    final categoriaBruta = texto('categoria').toLowerCase();
    final statusBruto = texto('status').toLowerCase();

    final mensagensLista = <SuporteMensagemModel>[];
    final rawMensagens = json['mensagens'] ?? base['mensagens'];
    if (rawMensagens is List) {
      for (final item in rawMensagens) {
        if (item is Map) {
          mensagensLista.add(
            SuporteMensagemModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final totalAnexosRaw = base['totalAnexos'];
    var totalAnexos = totalAnexosRaw is num
        ? totalAnexosRaw.toInt()
        : int.tryParse(totalAnexosRaw?.toString() ?? '') ?? 0;
    if (totalAnexos == 0 && mensagensLista.isNotEmpty) {
      totalAnexos = mensagensLista.fold<int>(
        0,
        (soma, msg) => soma + msg.anexos.length,
      );
    }

    final ultimaMsg = texto('ultimaMensagem').isNotEmpty
        ? texto('ultimaMensagem')
        : (mensagensLista.isNotEmpty ? mensagensLista.last.texto : '');

    return SuporteChamadoModel(
      id: texto('id'),
      categoria: rotulosCategoria.containsKey(categoriaBruta)
          ? categoriaBruta
          : 'duvida',
      assunto: texto('assunto'),
      status: rotulosStatus.containsKey(statusBruto) ? statusBruto : 'aberto',
      naoLidoUsuario: base['naoLidoUsuario'] == true,
      totalAnexos: totalAnexos >= 0 ? totalAnexos : 0,
      ultimaMensagem: ultimaMsg,
      criadoEm: parseData(base['criadoEm']),
      atualizadoEm: parseData(base['atualizadoEm']) ?? parseData(base['criadoEm']),
      mensagens: mensagensLista,
    );
  }

  Map<String, dynamic> toJson() => {
    if (id.isNotEmpty) 'id': id,
    'categoria': categoria,
    'assunto': assunto,
    'status': status,
    'naoLidoUsuario': naoLidoUsuario,
    'totalAnexos': totalAnexos,
    'ultimaMensagem': ultimaMensagem,
    if (criadoEm != null) 'criadoEm': criadoEm!.toIso8601String(),
    if (atualizadoEm != null) 'atualizadoEm': atualizadoEm!.toIso8601String(),
    if (mensagens.isNotEmpty)
      'mensagens': mensagens.map((m) => m.toJson()).toList(),
  };
}
