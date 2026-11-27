import 'package:transcriptions/core/domain/exceptions/auth_exception.dart';

String authErrorMessage(AuthErrorCode code) => switch (code) {
      AuthErrorCode.invalidPhone => 'Numéro de mobile invalide (ex. 06 12 34 56 78).',
      AuthErrorCode.invalidOtp => 'Code incorrect. Réessayez.',
      AuthErrorCode.otpExpired => 'Code expiré. Demandez un nouveau code.',
      AuthErrorCode.rateLimited => 'Trop de tentatives. Patientez quelques minutes.',
      AuthErrorCode.smsFailed => 'Envoi du SMS impossible. Réessayez plus tard.',
      AuthErrorCode.deviceAlreadyRegistered => 'Cet appareil est déjà rattaché à un autre compte.',
      AuthErrorCode.network => 'Serveur injoignable. Vérifiez la connexion ou l’URL du serveur.',
      AuthErrorCode.badServerUrl => 'Ce serveur ne répond pas comme l’API Transcriptions. Vérifiez l’URL.',
      AuthErrorCode.accountNotFound => 'Aucun compte pour ce numéro. Demandez à l’administrateur de le créer.',
      AuthErrorCode.unknown => 'Une erreur est survenue.',
    };
