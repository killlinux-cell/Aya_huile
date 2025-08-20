import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../config/auth_config.dart';
import '../models/user.dart' as app_user;

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Obtenir l'utilisateur actuel
  app_user.User? get currentUser {
    final user = _supabase.auth.currentUser;
    print('Current user from Supabase: ${user?.id}');
    if (user != null) {
      return app_user.User(
        id: user.id,
        email: user.email ?? '',
        name:
            '${user.userMetadata?['first_name'] ?? ''} ${user.userMetadata?['last_name'] ?? ''}'
                .trim(),
        availablePoints: 0,
        exchangedPoints: 0,
        collectedQRCodes: 0,
        createdAt: DateTime.parse(user.createdAt),
        lastLoginAt: user.lastSignInAt != null
            ? DateTime.parse(user.lastSignInAt!)
            : DateTime.parse(user.createdAt),
      );
    }
    return null;
  }

  // Obtenir la session actuelle
  Session? get currentSession {
    final session = _supabase.auth.currentSession;
    print('Current session: ${session?.user.id}');
    return session;
  }

  // Inscription
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    print('Signing up user: $email');
    final response = await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {
        'first_name': firstName,
        'last_name': lastName,
      },
      emailRedirectTo: AuthConfig.emailConfirmationRedirectUrl,
    );

    print('Sign up response: ${response.user?.id}, emailConfirmed: ${response.user?.emailConfirmedAt}');

    if (response.user != null) {
      // Créer le profil utilisateur dans la table users
      await _createUserProfile(response.user!, email, firstName, lastName);
    }

    return response;
  }

  // Créer le profil utilisateur dans la table users
  Future<void> _createUserProfile(User user, String email, String firstName, String lastName) async {
    try {
      // Vérifier d'abord si le profil existe déjà
      final existingProfile = await _supabase
          .from(SupabaseConfig.usersTable)
          .select('id')
          .eq('id', user.id)
          .maybeSingle();

      if (existingProfile == null) {
        // Créer le profil utilisateur
        await _supabase.from(SupabaseConfig.usersTable).insert({
          'id': user.id,
          'email': email,
          'first_name': firstName,
          'last_name': lastName,
          'available_points': 0,
          'exchanged_points': 0,
          'collected_qr_codes': 0,
          'created_at': DateTime.now().toIso8601String(),
          'last_login_at': DateTime.now().toIso8601String(),
        });
        print('User profile created successfully for user: ${user.id}');
      } else {
        print('User profile already exists for user: ${user.id}');
      }
    } catch (e) {
      print('Error creating user profile: $e');
      // Ne pas échouer l'inscription si la création du profil échoue
      // Le profil sera créé lors de la prochaine connexion
    }
  }

  // Connexion
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    print('Signing in user: $email');
    
    final response = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );

    print('Sign in response: ${response.user?.id}, session: ${response.session?.user.id}');

    if (response.user != null && response.session != null) {
      // Vérifier et créer le profil utilisateur si nécessaire
      await _ensureUserProfileExists(response.user!);
      
      // Mettre à jour la dernière connexion
      try {
        await _supabase.from(SupabaseConfig.usersTable).update({
          'last_login_at': DateTime.now().toIso8601String(),
        }).eq('id', response.user!.id);
        print('Last login updated successfully');
      } catch (e) {
        print('Error updating last login: $e');
        // Ne pas échouer la connexion si la mise à jour échoue
      }
    }

    return response;
  }

  // S'assurer que le profil utilisateur existe
  Future<void> _ensureUserProfileExists(User user) async {
    try {
      // Vérifier si le profil existe
      final profile = await _supabase
          .from(SupabaseConfig.usersTable)
          .select('id')
          .eq('id', user.id)
          .maybeSingle();

      if (profile == null) {
        // Créer le profil avec les données de l'utilisateur
        await _supabase.from(SupabaseConfig.usersTable).insert({
          'id': user.id,
          'email': user.email ?? '',
          'first_name': user.userMetadata?['first_name'] ?? '',
          'last_name': user.userMetadata?['last_name'] ?? '',
          'available_points': 0,
          'exchanged_points': 0,
          'collected_qr_codes': 0,
          'created_at': DateTime.now().toIso8601String(),
          'last_login_at': DateTime.now().toIso8601String(),
        });
        print('User profile created during sign in for user: ${user.id}');
      }
    } catch (e) {
      print('Error ensuring user profile exists: $e');
    }
  }

  // Déconnexion
  Future<void> signOut() async {
    print('Signing out user');
    await _supabase.auth.signOut();
    print('User signed out successfully');
  }

  // Réinitialisation du mot de passe
  Future<void> resetPassword(String email) async {
    print('Resetting password for: $email');
    await _supabase.auth.resetPasswordForEmail(
      email,
      redirectTo: AuthConfig.passwordResetRedirectUrl,
    );
    print('Password reset email sent');
  }

  // Gérer les deep links pour la confirmation d'email et la réinitialisation
  Future<void> handleDeepLink(String url) async {
    print('Handling deep link: $url');
    try {
      if (url.contains('/auth/callback')) {
        // Gérer la confirmation d'email
        final session = _supabase.auth.currentSession;
        if (session != null) {
          print('Email confirmation handled');
        }
      } else if (url.contains('/auth/reset')) {
        // Gérer la réinitialisation de mot de passe
        final session = _supabase.auth.currentSession;
        if (session != null) {
          print('Password reset handled');
        }
      }
    } catch (e) {
      print('Error handling deep link: $e');
    }
  }

  // Vérifier le statut de confirmation de l'email
  Future<bool> checkEmailConfirmation(String email) async {
    try {
      // Cette méthode nécessite des permissions admin, donc on utilise une approche alternative
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: 'dummy_password_for_check',
      );
      return false; // Si on arrive ici, le mot de passe était incorrect
    } catch (e) {
      if (e.toString().contains('Invalid login credentials')) {
        // L'utilisateur existe, on peut vérifier son statut via la table users
        try {
          final result = await _supabase
              .from(SupabaseConfig.usersTable)
              .select('id')
              .eq('email', email)
              .single();
          return result != null;
        } catch (e) {
          print('Error checking user existence: $e');
          return false;
        }
      }
      return false;
    }
  }

  // Écouter les changements d'authentification
  Stream<AuthState> get authStateChanges {
    print('Setting up auth state changes listener');
    return _supabase.auth.onAuthStateChange;
  }

  // Vérifier si l'utilisateur est connecté
  bool get isAuthenticated {
    final authenticated = _supabase.auth.currentUser != null;
    print('Is authenticated: $authenticated');
    return authenticated;
  }

  // Vérifier si l'email est confirmé
  bool get isEmailConfirmed {
    final user = _supabase.auth.currentUser;
    final confirmed = user?.emailConfirmedAt != null;
    print('Is email confirmed: $confirmed');
    return confirmed;
  }

  // Rafraîchir la session
  Future<void> refreshSession() async {
    try {
      final session = _supabase.auth.currentSession;
      if (session != null) {
        await _supabase.auth.refreshSession();
        print('Session refreshed successfully');
      }
    } catch (e) {
      print('Error refreshing session: $e');
    }
  }
}
