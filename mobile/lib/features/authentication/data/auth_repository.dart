import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/user_model.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider));
});

class AuthRepository {
  final ApiClient _api;
  final TokenStorage _storage;

  AuthRepository(this._api, this._storage);

  Future<WasteWiseUser> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? phone,
    String? producerSubType,
    String? organisationName,
  }) async {
    final resp = await _api.post('/auth/register', data: {
      'fullName': fullName,
      'email': email,
      'password': password,
      'role': role,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (producerSubType != null && producerSubType.isNotEmpty) 'producerSubType': producerSubType,
      if (organisationName != null && organisationName.isNotEmpty)
        'organisationName': organisationName,
    });
    final data = resp['data'] as Map<String, dynamic>;
    final tokens = data['tokens'] as Map<String, dynamic>;
    await _storage.saveTokens(
      accessToken: tokens['accessToken'] as String,
      refreshToken: tokens['refreshToken'] as String,
    );
    return WasteWiseUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<WasteWiseUser> login({required String email, required String password}) async {
    final resp = await _api.post('/auth/login', data: {
      'email': email,
      'password': password,
      'deviceInfo': 'WasteWise Flutter Mobile',
    });
    final data = resp['data'] as Map<String, dynamic>;
    final tokens = data['tokens'] as Map<String, dynamic>;
    await _storage.saveTokens(
      accessToken: tokens['accessToken'] as String,
      refreshToken: tokens['refreshToken'] as String,
    );
    return WasteWiseUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<WasteWiseUser?> restoreSession() async {
    final token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) return null;
    try {
      final resp = await _api.get('/auth/me');
      return WasteWiseUser.fromJson(resp['data'] as Map<String, dynamic>);
    } catch (_) {
      await _storage.clearTokens();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      final refresh = await _storage.getRefreshToken();
      await _api.post('/auth/logout', data: {if (refresh != null) 'refreshToken': refresh});
    } catch (_) {
      // Clear local tokens even if server call fails
    } finally {
      await _storage.clearTokens();
    }
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final resp = await _api.post('/auth/forgot-password', data: {'email': email});
    return resp['data'] as Map<String, dynamic>;
  }

  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    await _api.post('/auth/reset-password', data: {
      'email': email,
      'otpCode': otpCode,
      'newPassword': newPassword,
    });
  }

  Future<WasteWiseUser> updateProfile({
    String? fullName,
    String? phone,
    String? bio,
    String? producerSubType,
  }) async {
    await _api.patch('/users/me', data: {
      if (fullName != null) 'fullName': fullName,
      if (phone != null) 'phone': phone,
      if (bio != null) 'bio': bio,
      if (producerSubType != null) 'producerSubType': producerSubType,
    });
    final me = await _api.get('/auth/me');
    return WasteWiseUser.fromJson(me['data'] as Map<String, dynamic>);
  }

  Future<void> registerOrganisation({
    required String name,
    required String type,
    String? registrationNumber,
    String? description,
    List<String> acceptedCategories = const [],
  }) async {
    await _api.post('/organisations', data: {
      'name': name,
      'type': type,
      if (registrationNumber != null && registrationNumber.isNotEmpty)
        'registrationNumber': registrationNumber,
      if (description != null && description.isNotEmpty) 'description': description,
      'acceptedCategories': acceptedCategories,
    });
  }

  Future<void> submitVerification({
    required String organisationId,
    required String documentType,
    required String documentUrl,
    String? licenseNumber,
  }) async {
    await _api.post('/organisations/$organisationId/verification', data: {
      'documentType': documentType,
      'documentUrl': documentUrl,
      if (licenseNumber != null && licenseNumber.isNotEmpty) 'licenseNumber': licenseNumber,
    });
  }
}
