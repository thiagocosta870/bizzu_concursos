import 'package:cloud_firestore/cloud_firestore.dart';

class ConcursoModel {
  String? id;
  String nome;
  String dataProva;
  String cargo;
  String materias;

  ConcursoModel({
    this.id,
    required this.nome,
    required this.dataProva,
    required this.cargo,
    required this.materias,
  });

  /// Resiliente a tipos variados no Firestore, para que um documento
  /// diferente nunca derrube a lista inteira.
  factory ConcursoModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ConcursoModel(
      id: documentId,
      nome: _texto(map['nome']),
      dataProva: _lerData(map['dataProva']),
      cargo: _texto(map['cargo']),
      materias: _lerMaterias(map['materias']),
    );
  }

  static String _texto(dynamic valor) => valor?.toString() ?? '';

  /// `materias` normalmente é String `"A|B"`; se vier como List, junta com '|'.
  static String _lerMaterias(dynamic valor) {
    if (valor == null) return '';
    if (valor is List) {
      return valor
          .map((item) {
            if (item is Map) {
              return (item['nome'] ?? item['titulo'] ?? '').toString().trim();
            }
            return item?.toString().trim() ?? '';
          })
          .where((nome) => nome.isNotEmpty)
          .join('|');
    }
    return valor.toString();
  }

  /// `dataProva` normalmente é String `dd/MM/yyyy`; aceita também Timestamp,
  /// DateTime, epoch em ms e String `yyyy-MM-dd` / ISO.
  static String _lerData(dynamic valor) {
    if (valor == null) return '';
    if (valor is Timestamp) return _formatar(valor.toDate());
    if (valor is DateTime) return _formatar(valor);
    if (valor is num) {
      return _formatar(DateTime.fromMillisecondsSinceEpoch(valor.toInt()));
    }

    final texto = valor.toString().trim();
    final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(texto);
    if (iso != null) {
      return '${iso.group(3)!.padLeft(2, '0')}/'
          '${iso.group(2)!.padLeft(2, '0')}/${iso.group(1)}';
    }
    return texto;
  }

  static String _formatar(DateTime data) {
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    return '$dia/$mes/${data.year}';
  }

  Map<String, dynamic> toMap() {
    return {
      'nome': nome,
      'dataProva': dataProva,
      'cargo': cargo,
      'materias': materias,
    };
  }
}
