import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

const String kGoogleServerClientId =
    '1027627935829-vajhmctdd2noeteftldcr7qcmvaq4h0q.apps.googleusercontent.com';

/// Proje genelinde kullanılan tekil GoogleSignIn örneğini üretir.
GoogleSignIn getGoogleSignIn() {
  return GoogleSignIn(serverClientId: kGoogleServerClientId);
}

/// Firebase / Auth hatalarını sade ve kullanıcı dostu Türkçe mesaja dönüştürür.
/// Ham hata geliştirici loguna debugPrint ile yazılır.
String getAuthErrorMessage(dynamic error) {
  debugPrint('Auth Hatası: $error');

  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'network-request-failed':
        return 'İnternet bağlantınızı kontrol edin.';
      case 'credential-already-in-use':
        return 'Bu Google hesabı başka bir kullanıcıyla eşleşmiş durumda.';
      case 'requires-recent-login':
        return 'Güvenlik nedeniyle lütfen tekrar giriş yapın.';
      case 'user-disabled':
        return 'Bu kullanıcı hesabı devre dışı bırakılmış.';
      case 'user-not-found':
        return 'Kullanıcı hesabı bulunamadı.';
      case 'invalid-credential':
        return 'Giriş bilgileri doğrulanamadı, lütfen tekrar deneyin.';
      default:
        return 'İşlem gerçekleştirilemedi, lütfen tekrar deneyin.';
    }
  }

  return 'Bir hata oluştu, lütfen internet bağlantınızı kontrol edip tekrar deneyin.';
}
