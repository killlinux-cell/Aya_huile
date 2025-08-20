import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../screens/email_confirmation_screen.dart';
import '../screens/auth_screen.dart';

class DeepLinkService {
  static final DeepLinkService _instance = DeepLinkService._internal();
  factory DeepLinkService() => _instance;
  DeepLinkService._internal();

  // Gérer les deep links entrants
  static Future<void> handleDeepLink(String url) async {
    print('DeepLinkService: Handling URL: $url');
    
    try {
      if (url.contains('aya-huile-app://auth/callback')) {
        // Confirmation d'email
        print('DeepLinkService: Email confirmation link detected');
        await _handleEmailConfirmation();
      } else if (url.contains('aya-huile-app://auth/reset')) {
        // Réinitialisation de mot de passe
        print('DeepLinkService: Password reset link detected');
        await _handlePasswordReset();
      }
    } catch (e) {
      print('DeepLinkService: Error handling deep link: $e');
    }
  }

  // Gérer la confirmation d'email
  static Future<void> _handleEmailConfirmation() async {
    try {
      final supabase = Supabase.instance.client;
      
      // Vérifier si l'utilisateur est maintenant connecté
      final user = supabase.auth.currentUser;
      if (user != null && user.emailConfirmedAt != null) {
        print('DeepLinkService: Email confirmed successfully');
        // L'email a été confirmé avec succès
        // L'utilisateur sera redirigé vers l'écran principal
      } else {
        print('DeepLinkService: Email not confirmed yet');
        // L'email n'est pas encore confirmé
      }
    } catch (e) {
      print('DeepLinkService: Error in email confirmation: $e');
    }
  }

  // Gérer la réinitialisation de mot de passe
  static Future<void> _handlePasswordReset() async {
    try {
      final supabase = Supabase.instance.client;
      
      // Vérifier si l'utilisateur est connecté après la réinitialisation
      final user = supabase.auth.currentUser;
      if (user != null) {
        print('DeepLinkService: Password reset successful');
        // Le mot de passe a été réinitialisé avec succès
      } else {
        print('DeepLinkService: Password reset not completed');
        // La réinitialisation n'est pas encore terminée
      }
    } catch (e) {
      print('DeepLinkService: Error in password reset: $e');
    }
  }

  // Naviguer vers l'écran approprié
  static void navigateToScreen(BuildContext context, String url) {
    if (url.contains('aya-huile-app://auth/callback') ||
        url.contains('aya-huile-app://auth/reset')) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => const EmailConfirmationScreen(),
        ),
        (route) => false,
      );
    }
  }
}
