import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/core/domain/model/session.dart';

/// États de session ; pilotent la redirection du router (comme motorz).
///
/// - Anonymous      → OtpRequested   (requestOtp ; échoue si compte inconnu)
/// - OtpRequested   → Authenticated  (verifyOtp)
/// - Authenticated  → SessionExpired (401 `invalid_token` : un SMS repart seul)
/// - SessionExpired → OtpRequested   (SMS envoyé)
/// - tout état      → Anonymous      (déconnexion, retour)
sealed class SessionState {
  const SessionState();
}

class Anonymous extends SessionState {
  const Anonymous();
}

enum OtpReason { login, sessionExpired }

class OtpRequested extends SessionState {
  final PhoneNumber phone;
  final DateTime expiresAt;
  final OtpReason reason;

  const OtpRequested({required this.phone, required this.expiresAt, this.reason = OtpReason.login});
}

/// Session refusée par le serveur : le numéro étant connu, un code est
/// redemandé automatiquement. [error] non nul si cet envoi a échoué.
class SessionExpired extends SessionState {
  final PhoneNumber phone;
  final AuthErrorCode? error;

  const SessionExpired(this.phone, {this.error});
}

class Authenticated extends SessionState {
  final Session session;

  const Authenticated(this.session);
}
