import 'package:transcriptions/core/domain/model/server_info.dart';

abstract interface class SettingsRepository {
  Future<ApiSettings> load();
  Future<void> save(ApiSettings settings);
}
