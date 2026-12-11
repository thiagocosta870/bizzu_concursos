import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:bizzu_concursos/models/concurso_model.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';
import 'package:bizzu_concursos/models/repositories/assunto_repository.dart';
import 'package:bizzu_concursos/models/repositories/concurso_repository.dart';
import 'package:bizzu_concursos/models/repositories/material_estudo_repository.dart';

class MaterialEstudoController {
  late final MaterialEstudoRepository _repository = MaterialEstudoRepository();
  late final ConcursoRepository _concursoRepository = ConcursoRepository();
  late final AssuntoRepository _assuntoRepository = AssuntoRepository();

  String get _uid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw StateError('Entre na sua conta para acessar materiais.');
    }
    return uid;
  }

  Stream<List<MaterialEstudoModel>> streamMateriais() =>
      _repository.streamMateriais(_uid);

  Future<List<ConcursoModel>> buscarConcursosUsuario() =>
      _concursoRepository.buscarConcursos(_uid, relancarErro: true);

  Future<List<String>> buscarAssuntosDaMateria(
    String concursoId,
    String materia,
  ) async {
    final assuntos = await _assuntoRepository.buscarAssuntosDaMateria(
      _uid,
      concursoId,
      materia,
    );
    return _nomesUnicos(assuntos);
  }

  static List<String> extrairMateriasDoConcurso(ConcursoModel concurso) {
    final raw = concurso.materias;
    final separador = raw.contains('|') ? '|' : ',';
    return _nomesUnicos(raw.split(separador));
  }

  static List<String> _nomesUnicos(Iterable<String> nomes) {
    final vistos = <String>{};
    return nomes.map((nome) => nome.trim()).where((nome) {
      return nome.isNotEmpty && vistos.add(normalizarBusca(nome));
    }).toList();
  }

  static String normalizarUrl(String valor) {
    var texto = valor.trim();
    if (texto.isEmpty) throw const FormatException('Informe um link.');
    if (!texto.contains('://') &&
        !RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(texto)) {
      texto = 'https://$texto';
    }
    final uri = Uri.tryParse(texto);
    final host = uri?.host ?? '';
    final partesHost = host.split('.');
    final rotuloValido = RegExp(r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?$');
    final hostValido =
        partesHost.length >= 2 &&
        partesHost.every(
          (parte) => parte.length <= 63 && rotuloValido.hasMatch(parte),
        );
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.hasAuthority ||
        !hostValido ||
        uri.userInfo.isNotEmpty ||
        texto.contains(RegExp(r'\s'))) {
      throw const FormatException('Informe uma URL válida (http ou https).');
    }
    return uri.toString();
  }

  Future<void> salvarMaterial({
    required String materia,
    required String assunto,
    String? concursoId,
    required String titulo,
    required String url,
    required String tipo,
  }) async {
    final urlNormalizada = normalizarUrl(url);
    if (!const {'video', 'pdf', 'site', 'outro'}.contains(tipo)) {
      throw const FormatException('Selecione um tipo de material válido.');
    }
    final tituloFinal = titulo.trim().isNotEmpty
        ? titulo.trim()
        : assunto.trim().isNotEmpty
        ? assunto.trim()
        : Uri.parse(urlNormalizada).host;
    final material = MaterialEstudoModel(
      id: '',
      materia: materia.trim(),
      assunto: assunto.trim(),
      concursoId: concursoId?.trim(),
      titulo: tituloFinal,
      url: urlNormalizada,
      tipo: tipo,
      criadoEm: DateTime.now().millisecondsSinceEpoch,
    );
    await _repository.salvarMaterial(_uid, material);
  }

  Future<void> excluirMaterial(String materialId) =>
      _repository.excluirMaterial(_uid, materialId);

  Future<void> abrirLink(String url) async {
    final uri = Uri.parse(normalizarUrl(url));
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Não foi possível abrir o link.');
      }
    } catch (_) {
      throw StateError(
        'Não foi possível abrir o link. Verifique seu navegador.',
      );
    }
  }

  static String normalizarBusca(String valor) {
    const acentos = <String, String>{
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'å': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
      'ý': 'y',
      'ÿ': 'y',
    };
    final texto = valor.trim().toLowerCase().replaceAllMapped(
      RegExp(r'[áàâãäåéèêëíìîïóòôõöúùûüçñýÿ]'),
      (match) => acentos[match.group(0)]!,
    );
    return texto
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static List<MaterialEstudoModel> filtrarMateriais(
    List<MaterialEstudoModel> materiais, {
    required String busca,
    required String tipo,
  }) {
    final termo = normalizarBusca(busca);
    return materiais.where((material) {
      if (tipo != 'todos' && material.tipo != tipo) return false;
      final texto = normalizarBusca(
        '${material.titulo} ${material.materia} ${material.assunto}',
      );
      return texto.contains(termo);
    }).toList();
  }

  static List<MaterialEstudoModel> materiaisDoAssunto(
    List<MaterialEstudoModel> materiais,
    String materia,
    String assunto,
  ) {
    final materiaNormalizada = normalizarBusca(materia);
    final assuntoNormalizado = normalizarBusca(assunto);
    return materiais
        .where(
          (material) =>
              normalizarBusca(material.materia) == materiaNormalizada &&
              normalizarBusca(material.assunto) == assuntoNormalizado,
        )
        .toList();
  }
}
