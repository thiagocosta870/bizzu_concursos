import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:bizzu_concursos/models/plano_model.dart';

class PlanoRepository {
  final FirebaseFirestore? _injectedFirestore;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  PlanoRepository({FirebaseFirestore? firestore})
    : _injectedFirestore = firestore;

  Stream<ConfigPlanosModel> observarConfigPlanos() => _firestore
      .collection('configuracoes')
      .doc('planos')
      .snapshots()
      .map((snapshot) => ConfigPlanosModel.fromMap(snapshot.data()))
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (_, _, sink) => sink.add(ConfigPlanosModel.padrao()),
        ),
      );

  Stream<Map<String, dynamic>> observarDadosPlanoUsuario(String uid) =>
      _firestore
          .collection('usuarios')
          .doc(uid)
          .snapshots()
          .map((snapshot) => snapshot.data() ?? <String, dynamic>{})
          .transform(
            StreamTransformer.fromHandlers(
              handleError: (_, _, sink) => sink.add(<String, dynamic>{}),
            ),
          );
}
