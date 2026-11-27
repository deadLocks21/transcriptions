import 'package:shared_preferences/shared_preferences.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/services/settings.repository.dart';

/// URL du serveur, dans les préférences de l'app.
class SharedPrefsSettingsRepository implements SettingsRepository {
  static const _urlKey = 'transcriptions.api_base_url';
  // Ancien jeton partagé (avant la connexion par SMS) : effacé au premier enregistrement.
  static const _legacyTokenKey = 'transcriptions.api_token';

  final ApiSettings defaults;

  const SharedPrefsSettingsRepository({this.defaults = ApiSettings.empty});

  @override
  Future<ApiSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ApiSettings(baseUrl: prefs.getString(_urlKey) ?? defaults.baseUrl);
  }

  @override
  Future<void> save(ApiSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, settings.baseUrl);
    await prefs.remove(_legacyTokenKey);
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
