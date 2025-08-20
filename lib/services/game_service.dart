import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

class GameService {
  static const String _lastPlayedKey = 'last_played_';
  static const String _gameHistoryKey = 'game_history_';

  // Vérifier si l'utilisateur peut jouer aujourd'hui
  static Future<bool> canPlayToday(String userId, String gameType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPlayedKey = '${_lastPlayedKey}${gameType}_$userId';
      final lastPlayedDate = prefs.getString(lastPlayedKey);
      
      if (lastPlayedDate == null) {
        return true; // Première fois qu'il joue
      }
      
      final lastPlayed = DateTime.parse(lastPlayedDate);
      final today = DateTime.now();
      
      // Vérifier si c'est le même jour
      return !_isSameDay(lastPlayed, today);
    } catch (e) {
      print('Error checking if user can play: $e');
      return true; // En cas d'erreur, permettre de jouer
    }
  }

  // Marquer que l'utilisateur a joué aujourd'hui
  static Future<void> markPlayedToday(String userId, String gameType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPlayedKey = '${_lastPlayedKey}${gameType}_$userId';
      final today = DateTime.now().toIso8601String();
      
      await prefs.setString(lastPlayedKey, today);
    } catch (e) {
      print('Error marking game as played: $e');
    }
  }

  // Enregistrer l'historique du jeu
  static Future<void> recordGameHistory(String userId, String gameType, int pointsWon, int cost) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyKey = '${_gameHistoryKey}${gameType}_$userId';
      
      // Récupérer l'historique existant
      final historyString = prefs.getString(historyKey) ?? '[]';
      List<Map<String, dynamic>> history = [];
      
      try {
        history = List<Map<String, dynamic>>.from(
          (historyString as String).split(',').where((e) => e.isNotEmpty).map((e) {
            final parts = e.split('|');
            return {
              'date': parts[0],
              'pointsWon': int.parse(parts[1]),
              'cost': int.parse(parts[2]),
            };
          })
        );
      } catch (e) {
        print('Error parsing history: $e');
        history = [];
      }
      
      // Ajouter la nouvelle partie
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      history.add({
        'date': today,
        'pointsWon': pointsWon,
        'cost': cost,
      });
      
      // Garder seulement les 30 derniers jours
      if (history.length > 30) {
        history = history.sublist(history.length - 30);
      }
      
      // Sauvegarder l'historique
      final newHistoryString = history.map((game) => 
        '${game['date']}|${game['pointsWon']}|${game['cost']}'
      ).join(',');
      
      await prefs.setString(historyKey, newHistoryString);
    } catch (e) {
      print('Error recording game history: $e');
    }
  }

  // Obtenir l'historique des jeux
  static Future<List<Map<String, dynamic>>> getGameHistory(String userId, String gameType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyKey = '${_gameHistoryKey}${gameType}_$userId';
      final historyString = prefs.getString(historyKey) ?? '';
      
      if (historyString.isEmpty) return [];
      
      return historyString.split(',').where((e) => e.isNotEmpty).map((e) {
        final parts = e.split('|');
        return {
          'date': parts[0],
          'pointsWon': int.parse(parts[1]),
          'cost': int.parse(parts[2]),
        };
      }).toList();
    } catch (e) {
      print('Error getting game history: $e');
      return [];
    }
  }

  // Obtenir les statistiques du jeu
  static Future<Map<String, dynamic>> getGameStats(String userId, String gameType) async {
    try {
      final history = await getGameHistory(userId, gameType);
      
      if (history.isEmpty) {
        return {
          'totalGames': 0,
          'totalPointsWon': 0,
          'totalCost': 0,
          'averagePointsWon': 0,
          'bestWin': 0,
        };
      }
      
      final totalGames = history.length;
      final totalPointsWon = history.fold<int>(0, (sum, game) => sum + (game['pointsWon'] as int));
      final totalCost = history.fold<int>(0, (sum, game) => sum + (game['cost'] as int));
      final averagePointsWon = totalPointsWon / totalGames;
      final bestWin = history.fold<int>(0, (max, game) => 
        (game['pointsWon'] as int) > max ? (game['pointsWon'] as int) : max
      );
      
      return {
        'totalGames': totalGames,
        'totalPointsWon': totalPointsWon,
        'totalCost': totalCost,
        'averagePointsWon': averagePointsWon.round(),
        'bestWin': bestWin,
        'netProfit': totalPointsWon - totalCost,
      };
    } catch (e) {
      print('Error getting game stats: $e');
      return {
        'totalGames': 0,
        'totalPointsWon': 0,
        'totalCost': 0,
        'averagePointsWon': 0,
        'bestWin': 0,
        'netProfit': 0,
      };
    }
  }

  // Réinitialiser l'historique (pour les tests)
  static Future<void> resetGameHistory(String userId, String gameType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPlayedKey = '${_lastPlayedKey}${gameType}_$userId';
      final historyKey = '${_gameHistoryKey}${gameType}_$userId';
      
      await prefs.remove(lastPlayedKey);
      await prefs.remove(historyKey);
    } catch (e) {
      print('Error resetting game history: $e');
    }
  }

  // Vérifier si deux dates sont le même jour
  static bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
           date1.month == date2.month &&
           date1.day == date2.day;
  }

  // Obtenir le temps restant avant de pouvoir rejouer
  static Future<Duration?> getTimeUntilNextPlay(String userId, String gameType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPlayedKey = '${_lastPlayedKey}${gameType}_$userId';
      final lastPlayedDate = prefs.getString(lastPlayedKey);
      
      if (lastPlayedDate == null) {
        return Duration.zero; // Peut jouer maintenant
      }
      
      final lastPlayed = DateTime.parse(lastPlayedDate);
      final today = DateTime.now();
      
      if (_isSameDay(lastPlayed, today)) {
        // Calculer le temps jusqu'à minuit
        final tomorrow = DateTime(today.year, today.month, today.day + 1);
        return tomorrow.difference(today);
      }
      
      return Duration.zero; // Peut jouer maintenant
    } catch (e) {
      print('Error getting time until next play: $e');
      return Duration.zero;
    }
  }
}
