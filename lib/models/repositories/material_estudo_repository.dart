import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:bizzu_concursos/models/material_estudo_model.dart';

class MaterialEstudoRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _colecao(String uid) =>
      _firestore.collection('usuarios').doc(uid).collection('materiais_estudo');

  Stream<List<MaterialEstudoModel>> streamMateriais(String uid) => _colecao(uid)
      .orderBy('criadoEm', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => MaterialEstudoModel.fromMap(doc.data(), doc.id))
            .toList(),
      );

  Future<void> salvarMaterial(String uid, MaterialEstudoModel material) async {
    await _colecao(uid).add(material.toMap());
  }

  Future<void> excluirMaterial(String uid, String materialId) async {
    await _colecao(uid).doc(materialId).delete();
  }
}
