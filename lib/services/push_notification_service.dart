import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) debugPrint('Notificação recebida em background.');
}

class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService _instancia = PushNotificationService._();
  factory PushNotificationService() => _instancia;

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _mensagemSubscription;
  bool _inicializado = false;

  Future<void> inicializar() async {
    if (_inicializado) return;
    NotificationSettings settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      if (kDebugMode) debugPrint('Permissão de notificações concedida.');

      String? token = await _fcm.getToken();

      if (token != null) {
        await _salvarTokenNoBanco(token);
      }

      _tokenSubscription = _fcm.onTokenRefresh.listen((novoToken) {
        _salvarTokenNoBanco(novoToken);
      });

      _mensagemSubscription = FirebaseMessaging.onMessage.listen((_) {
        if (kDebugMode) debugPrint('Notificação recebida com o app aberto.');
      });

      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );
      _inicializado = true;
    } else {
      if (kDebugMode) debugPrint('Permissão de notificações negada.');
    }
  }

  Future<void> _salvarTokenNoBanco(String token) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId != null) {
        await _db.collection('usuarios').doc(userId).update({
          'fcmToken': token,
        });
        if (kDebugMode) debugPrint('Token FCM vinculado.');
      }
    } catch (_) {
      if (kDebugMode) debugPrint('Não foi possível vincular o token FCM.');
    }
  }

  Future<void> desvincularToken() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      final token = await _fcm.getToken();
      final referencia = _db.collection('usuarios').doc(uid);
      await _db.runTransaction((transacao) async {
        final documento = await transacao.get(referencia);
        if (documento.exists && documento.data()?['fcmToken'] == token) {
          transacao.update(referencia, {'fcmToken': FieldValue.delete()});
        }
      });
    }
    await _tokenSubscription?.cancel();
    await _mensagemSubscription?.cancel();
    await _fcm.deleteToken();
    _tokenSubscription = null;
    _mensagemSubscription = null;
    _inicializado = false;
  }
}
