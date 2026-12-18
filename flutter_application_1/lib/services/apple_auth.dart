import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// "Apple ile Giriş" yalnızca iOS'ta gösterilir.
/// App Store kuralı 4.8: Google ile giriş sunan uygulama Apple ile girişi de sunmalı.
bool get appleGirisiVar => !kIsWeb && Platform.isIOS;

AppleAuthProvider _saglayici() => AppleAuthProvider()
  ..addScope('email')
  ..addScope('name');

/// Kullanıcı Apple penceresini kapattıysa true.
bool appleIptalMi(Object e) =>
    e is FirebaseAuthException && (e.code == 'canceled' || e.code == 'web-context-canceled' || e.code.contains('cancel'));

Future<UserCredential> appleIleGirisYap() => FirebaseAuth.instance.signInWithProvider(_saglayici());

/// Misafir hesabını Apple hesabına bağlar.
/// Dönüş: true = bağlandı, false = bu Apple hesabı zaten kayıtlı olduğu için ona geçildi.
Future<bool> appleHesabiniBagla(User user) async {
  try {
    await user.linkWithProvider(_saglayici());
    return true;
  } on FirebaseAuthException catch (e) {
    if (e.code == 'credential-already-in-use') {
      final cred = e.credential;
      if (cred != null) {
        await FirebaseAuth.instance.signInWithCredential(cred);
      } else {
        await FirebaseAuth.instance.signInWithProvider(_saglayici());
      }
      return false;
    }
    rethrow;
  }
}

bool appleKullanicisiMi(User user) => user.providerData.any((p) => p.providerId == 'apple.com');

/// Apple kuralı: hesap silinirken "Apple ile Giriş" jetonları iptal edilmelidir.
/// Kullanıcıyı Apple ile yeniden doğrular (silme için "yakın zamanda giriş" şartını da karşılar)
/// ve dönen yetki koduyla jetonu iptal eder.
Future<void> appleJetonunuIptalEt(User user) async {
  final cred = await user.reauthenticateWithProvider(_saglayici());
  final kod = cred.additionalUserInfo?.authorizationCode;
  if (kod != null) {
    await FirebaseAuth.instance.revokeTokenWithAuthorizationCode(kod);
  }
}
