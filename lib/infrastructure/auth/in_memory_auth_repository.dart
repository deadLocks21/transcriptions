import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';
import 'package:transcriptions/core/domain/model/phone_number.dart';
import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/core/domain/services/auth.repository.dart';

/// Auth du mode démo (`memory`) : pas de SMS, le code est toujours [demoCode].
/// Simule le provisioning serveur : seul [demoPhone] a un compte.
class InMemoryAuthRepository implements AuthRepository {
  static const demoPhone = '+33612345678';
  static const demoCode = '000000';

  @override
  Future<DateTime> requestOtp(PhoneNumber phone) async {
    if (phone.e164 != demoPhone) throw const AuthException(AuthErrorCode.accountNotFound);
    return DateTime.now().add(const Duration(minutes: 5));
  }

  @override
  Future<Session> verifyOtp({required PhoneNumber phone, required String code, required Device device}) async {
    if (phone.e164 != demoPhone) throw const AuthException(AuthErrorCode.accountNotFound);
    if (code != demoCode) throw const AuthException(AuthErrorCode.invalidOtp);
    return Session(
      jwt: 'demo.jwt',
      user: User(id: 'demo-user', firstName: 'Compte', lastName: 'démo', phoneNumber: phone.e164),
      device: device,
    );
  }

  @override
  Future<void> logout() async {}
}
