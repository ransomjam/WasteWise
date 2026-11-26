import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../domain/user_model.dart';

class AuthState {
  final WasteWiseUser? user;
  final bool isLoading;
  final bool initialized;
  final String? error;
  final String selectedRegistrationRole;

  const AuthState({
    this.user,
    this.isLoading = false,
    this.initialized = false,
    this.error,
    this.selectedRegistrationRole = 'WASTE_PRODUCER',
  });

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    WasteWiseUser? user,
    bool clearUser = false,
    bool? isLoading,
    bool? initialized,
    String? error,
    bool clearError = false,
    String? selectedRegistrationRole,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      initialized: initialized ?? this.initialized,
      error: clearError ? null : (error ?? this.error),
      selectedRegistrationRole: selectedRegistrationRole ?? this.selectedRegistrationRole,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;

  AuthNotifier(this._repo) : super(const AuthState()) {
    initialize();
  }

  Future<void> initialize() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final user = await _repo.restoreSession();
    state = state.copyWith(user: user, isLoading: false, initialized: true);
  }

  void setSelectedRole(String roleCode) {
    state = state.copyWith(selectedRegistrationRole: roleCode);
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.login(email: email.trim(), password: password);
      state = state.copyWith(user: user, isLoading: false, initialized: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? producerSubType,
    String? organisationName,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.register(
        fullName: fullName.trim(),
        email: email.trim(),
        password: password,
        role: state.selectedRegistrationRole,
        phone: phone?.trim(),
        producerSubType: producerSubType,
        organisationName: organisationName?.trim(),
      );
      state = state.copyWith(user: user, isLoading: false, initialized: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> refreshUser() async {
    final user = await _repo.restoreSession();
    if (user != null) {
      state = state.copyWith(user: user);
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    state = state.copyWith(clearUser: true, clearError: true);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authRepositoryProvider));
});
