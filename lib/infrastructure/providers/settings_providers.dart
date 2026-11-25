import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:transcriptions/core/domain/model/server_info.dart';
import 'package:transcriptions/core/domain/services/settings.repository.dart';
import 'package:transcriptions/infrastructure/settings/shared_prefs_settings_repository.dart';

part 'settings_providers.g.dart';

const _envBaseUrl = String.fromEnvironment('API_BASE_URL');
const _envToken = String.fromEnvironment('API_TOKEN');

/// Sur web, l'app est servie par le même hôte que l'API (préfixe `/api`, cf.
/// README) ; ailleurs, `--dart-define=API_BASE_URL=…` ou réglages.
String defaultBaseUrl() => _envBaseUrl.isNotEmpty ? _envBaseUrl : (kIsWeb ? '${Uri.base.origin}/api' : '');

@Riverpod(keepAlive: true)
SettingsRepository settingsRepository(Ref ref) =>
    SharedPrefsSettingsRepository(defaults: ApiSettings(baseUrl: defaultBaseUrl(), token: _envToken));

@Riverpod(keepAlive: true)
class ApiSettingsController extends _$ApiSettingsController {
  @override
  Future<ApiSettings> build() => ref.watch(settingsRepositoryProvider).load();

  Future<void> save(ApiSettings settings) async {
    final normalized = ApiSettings(baseUrl: normalizeBaseUrl(settings.baseUrl), token: settings.token.trim());
    await ref.read(settingsRepositoryProvider).save(normalized);
    state = AsyncData(normalized);
  }
}

/// Schéma ajouté si absent, slash final retiré (`memory` laissé tel quel).
String normalizeBaseUrl(String raw) {
  var url = raw.trim();
  if (url.isEmpty || url == 'memory') return url;
  if (!url.contains('://')) {
    final local = url.startsWith('localhost') || url.startsWith('127.0.0.1');
    url = '${local ? 'http' : 'https'}://$url';
  }
  return url.replaceFirst(RegExp(r'/+$'), '');
}
