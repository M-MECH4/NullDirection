import 'package:flutter/foundation.dart';

import 'package:null_direction/data/repositories/app_repository.dart';
import 'package:null_direction/domain/models/app_user.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required this._repository});

  final AppRepository _repository;

  AppUser? _currentUser;
  AppUser? get currentUser => _currentUser;

  bool _isInitializing = true;
  bool get isInitializing => _isInitializing;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      _currentUser = await _repository.restoreSession();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _repository.login(
        email: email,
        password: password,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String realName,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _repository.register(
        email: email,
        password: password,
        realName: realName,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
