import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../usuario_model.dart';
import '../textos_legais.dart';
import 'IAuthenticationRepository.dart';
import 'IUserPersistenceRepository.dart';

class CadastroRepository
    implements IAuthenticationRepository, IUserPersistenceRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<String> cadastrarUsuarioComEmail(UsuarioModel usuario) async {
    UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
      email: usuario.email,
      password: usuario.senha,
    );

    String uid = userCredential.user!.uid;

    try {
      await _firestore.collection('usuarios').doc(uid).set({
        'uid': uid,
        'nome': usuario.nome,
        'email': usuario.email,
        'criadoEm': Timestamp.now(),
        'termosAceitosEm': FieldValue.serverTimestamp(),
        'versaoPolitica': TextosLegais.versaoPolitica,
      });
    } catch (_) {
      try {
        await userCredential.user?.delete();
      } catch (_) {}
      rethrow;
    }

    return uid;
  }

  @override
  Future<void> salvarUsuarioNoFirestore(
    String uid,
    String nome,
    String email,
  ) async {
    final referencia = _firestore.collection('usuarios').doc(uid);
    await _firestore.runTransaction((transacao) async {
      final existente = await transacao.get(referencia);
      transacao.set(referencia, {
        'uid': uid,
        'nome': nome,
        'email': email,
        if (!existente.exists) 'criadoEm': FieldValue.serverTimestamp(),
        if (existente.data()?['termosAceitosEm'] == null ||
            existente.data()?['versaoPolitica'] !=
                TextosLegais.versaoPolitica) ...{
          'termosAceitosEm': FieldValue.serverTimestamp(),
          'versaoPolitica': TextosLegais.versaoPolitica,
        },
      }, SetOptions(merge: true));
    });
  }

  Future<bool> possuiAceite(String uid) async {
    final documento = await _firestore.collection('usuarios').doc(uid).get();
    return aceiteAtual(documento.data());
  }

  static bool aceiteAtual(Map<String, dynamic>? dados) {
    return dados?['termosAceitosEm'] != null &&
        dados?['versaoPolitica'] == TextosLegais.versaoPolitica;
  }

  Future<void> registrarAceite(String uid) =>
      _firestore.collection('usuarios').doc(uid).set({
        'termosAceitosEm': FieldValue.serverTimestamp(),
        'versaoPolitica': TextosLegais.versaoPolitica,
      }, SetOptions(merge: true));
}
