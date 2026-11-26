import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const _accessTokenKey = 'ww_access_token';
  static const _refreshTokenKey = 'ww_refresh_token';
  static const _onboardingDoneKey = 'ww_onboarding_done';
  static const _selectedRoleKey = 'ww_selected_role';

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _secure.write(key: _accessTokenKey, value: accessToken);
    await _secure.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<String?> getAccessToken() => _secure.read(key: _accessTokenKey);
  Future<String?> getRefreshToken() => _secure.read(key: _refreshTokenKey);

  Future<void> clearTokens() async {
    await _secure.delete(key: _accessTokenKey);
    await _secure.delete(key: _refreshTokenKey);
  }

  Future<bool> isOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingDoneKey) ?? false;
  }

  Future<void> setOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingDoneKey, true);
  }

  Future<String?> getSelectedRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_selectedRoleKey);
  }

  Future<void> setSelectedRole(String roleCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_selectedRoleKey, roleCode);
  }
}
