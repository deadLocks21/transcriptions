import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transcriptions/core/domain/model/session.dart';
import 'package:transcriptions/core/domain/services/session.repository.dart';

/// UUID v4 (identifiant d'appareil).
String newDeviceId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Nom lisible de l'appareil, affiché côté serveur.
String defaultDeviceName() => kIsWeb ? 'web' : defaultTargetPlatform.name;

Map<String, dynamic> _userToJson(User u) =>
    {'id': u.id, 'first_name': u.firstName, 'last_name': u.lastName, 'phone_number': u.phoneNumber};

User _userFromJson(Map<String, dynamic> j) => User(
      id: j['id'] as String,
      firstName: j['first_name'] as String,
      lastName: j['last_name'] as String,
      phoneNumber: j['phone_number'] as String,
    );

/// Session dans les préférences de l'app (stockage local non chiffré, comme
/// motorz). L'identifiant d'appareil survit à la déconnexion.
class SharedPrefsSessionRepository implements SessionRepository {
  static const _jwtKey = 'transcriptions.jwt';
  static const _userKey = 'transcriptions.user';
  static const _deviceIdKey = 'transcriptions.device_id';

  @override
  Future<Session?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final jwt = prefs.getString(_jwtKey);
    final user = prefs.getString(_userKey);
    final deviceId = prefs.getString(_deviceIdKey);
    if (jwt == null || user == null || deviceId == null) return null;
    return Session(
      jwt: jwt,
      user: _userFromJson(jsonDecode(user) as Map<String, dynamic>),
      device: Device(id: deviceId, name: defaultDeviceName()),
    );
  }

  @override
  Future<void> write(Session session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_jwtKey, session.jwt);
    await prefs.setString(_userKey, jsonEncode(_userToJson(session.user)));
    await prefs.setString(_deviceIdKey, session.device.id);
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_jwtKey);
    await prefs.remove(_userKey);
  }

  @override
  Future<Device> readOrCreateDevice() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceIdKey);
    if (id == null) {
      id = newDeviceId();
      await prefs.setString(_deviceIdKey, id);
    }
    return Device(id: id, name: defaultDeviceName());
  }
}

/// Session en mémoire (tests).
class InMemorySessionRepository implements SessionRepository {
  Session? _session;
  Device? _device;

  InMemorySessionRepository([this._session]) : _device = _session?.device;

  @override
  Future<Session?> read() async => _session;

  @override
  Future<void> write(Session session) async {
    _session = session;
    _device = session.device;
  }

  @override
  Future<void> clear() async => _session = null;

  @override
  Future<Device> readOrCreateDevice() async => _device ??= Device(id: newDeviceId(), name: 'test');
}
