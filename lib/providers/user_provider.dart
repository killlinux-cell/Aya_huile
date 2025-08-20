import 'package:flutter/foundation.dart';
import '../models/user.dart' as app_user;
import '../models/qr_code.dart';
import '../services/user_service.dart';
import '../services/auth_service.dart';

class UserProvider with ChangeNotifier {
  app_user.User? _user;
  List<QRCode> _collectedQRCodes = [];
  bool _isLoading = false;
  String? _error;

  final UserService _userService = UserService();
  final AuthService _authService = AuthService();

  app_user.User? get user => _user;
  List<QRCode> get collectedQRCodes => _collectedQRCodes;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Initialiser le provider
  void initialize() {
    _checkCurrentUser();
  }

  // Vérifier l'utilisateur actuel
  Future<void> _checkCurrentUser() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      if (_authService.isAuthenticated) {
        final currentUser = _authService.currentUser;
        if (currentUser != null) {
          print('Current user from AuthService: ${currentUser.id}');
          await loadUserData(currentUser.id);
        } else {
          print('No current user found in AuthService');
        }
      } else {
        print('User not authenticated');
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Erreur lors de la vérification de l\'utilisateur: $e';
      print('Error in _checkCurrentUser: $e');
      _isLoading = false;
      notifyListeners();
    }
  }

  // Rafraîchir les données utilisateur
  Future<void> refreshUserData() async {
    if (_authService.isAuthenticated) {
      final currentUser = _authService.currentUser;
      if (currentUser != null) {
        print('Refreshing user data for: ${currentUser.id}');
        await loadUserData(currentUser.id);
      }
    }
  }

  void setUser(app_user.User user) {
    _user = user;
    notifyListeners();
  }

  Future<void> loadUserData(String userId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      print('Loading user data for ID: $userId');
      
      // Essayer d'abord de charger depuis la table users
      final userData = await _userService.getUserData(userId);
      if (userData != null) {
        _user = userData;
        print('User data loaded from table: ${userData.name}, Points: ${userData.availablePoints}');
      } else {
        print('No user data found in table for ID: $userId');
        
        // Si pas de données dans la table, utiliser les données de l'AuthService
        final authUser = _authService.currentUser;
        if (authUser != null && authUser.id == userId) {
          _user = authUser;
          print('Using AuthService data as fallback');
        }
      }

      // Charger les codes QR collectés
      try {
        final qrCodes = await _userService.getUserQRCodes(userId);
        _collectedQRCodes = qrCodes;
        print('QR codes loaded: ${qrCodes.length}');
      } catch (e) {
        print('Error loading QR codes: $e');
        _collectedQRCodes = [];
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Erreur lors du chargement des données: $e';
      print('Error loading user data: $e');
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updatePoints(int availablePoints, int exchangedPoints) async {
    if (_user != null) {
      try {
        await _userService.updateUserPoints(
            _user!.id, availablePoints, exchangedPoints);
        _user = _user!.copyWith(
          availablePoints: availablePoints,
          exchangedPoints: exchangedPoints,
        );
        notifyListeners();
        print('Points updated: Available: $availablePoints, Exchanged: $exchangedPoints');
      } catch (e) {
        _error = 'Erreur lors de la mise à jour des points: $e';
        notifyListeners();
      }
    }
  }

  Future<void> addQRCode(QRCode qrCode) async {
    if (_user != null) {
      try {
        await _userService.addQRCode(_user!.id, qrCode);

        _collectedQRCodes.add(qrCode);
        _user = _user!.copyWith(
          availablePoints: _user!.availablePoints + qrCode.points,
          collectedQRCodes: _user!.collectedQRCodes + 1,
        );
        notifyListeners();
        print('QR code added: +${qrCode.points} points, Total: ${_user!.availablePoints}');
      } catch (e) {
        _error = 'Erreur lors de l\'ajout du code QR: $e';
        notifyListeners();
      }
    }
  }

  Future<bool> hasQRCode(String code) async {
    if (_user != null) {
      return await _userService.hasQRCode(_user!.id, code);
    }
    return false;
  }

  Future<void> exchangePoints(int points) async {
    if (_user != null && _user!.availablePoints >= points) {
      try {
        final newAvailablePoints = _user!.availablePoints - points;
        final newExchangedPoints = _user!.exchangedPoints + points;

        await _userService.updateUserPoints(
            _user!.id, newAvailablePoints, newExchangedPoints);

        _user = _user!.copyWith(
          availablePoints: newAvailablePoints,
          exchangedPoints: newExchangedPoints,
        );
        notifyListeners();
        print('Points exchanged: -$points, Available: $newAvailablePoints, Exchanged: $newExchangedPoints');
      } catch (e) {
        _error = 'Erreur lors de l\'échange de points: $e';
        notifyListeners();
      }
    }
  }

  // Méthode pour jouer à un jeu et gagner/perdre des points
  Future<void> playGame(int cost, int pointsWon) async {
    if (_user != null && _user!.availablePoints >= cost) {
      try {
        final newAvailablePoints = _user!.availablePoints - cost + pointsWon;
        
        await _userService.updateUserPoints(
            _user!.id, newAvailablePoints, _user!.exchangedPoints);

        _user = _user!.copyWith(
          availablePoints: newAvailablePoints,
        );
        notifyListeners();
        print('Game played: Cost: $cost, Won: $pointsWon, New balance: $newAvailablePoints');
      } catch (e) {
        _error = 'Erreur lors du jeu: $e';
        notifyListeners();
      }
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Réinitialiser le provider
  void reset() {
    _user = null;
    _collectedQRCodes = [];
    _error = null;
    _isLoading = false;
    notifyListeners();
  }
}
