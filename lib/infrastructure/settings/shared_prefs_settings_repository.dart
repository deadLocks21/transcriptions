import 'package:shared_preferences/shared_preferences.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/services/settings.repository.dart';

/// Réglages de connexion. Outil perso : le jeton est stocké dans les
/// préférences de l'app (pas de trousseau, pour rester simple sur toutes les
/// plateformes).
class SharedPrefsSettingsRepository implements SettingsRepository {
  static const _urlKey = 'transcriptions.api_base_url';
  static const _tokenKey = 'transcriptions.api_token';

  final ApiSettings defaults;

  const SharedPrefsSettingsRepository({this.defaults = ApiSettings.empty});

  @override
  Future<ApiSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ApiSettings(
      baseUrl: prefs.getString(_urlKey) ?? defaults.baseUrl,
      token: prefs.getString(_tokenKey) ?? defaults.token,
    );
  }

  @override
  Future<void> save(ApiSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, settings.baseUrl);
    await prefs.setString(_tokenKey, settings.token);
  }
}

class InMemorySettingsRepository implements SettingsRepository {
  ApiSettings _settings;

  InMemorySettingsRepository([this._settings = ApiSettings.empty]);

  @override
  Future<ApiSettings> load() async => _settings;

  @override
  Future<void> save(ApiSettings settings) async => _settings = settings;
}
