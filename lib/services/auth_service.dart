import 'package:firebase_auth/firebase_auth.dart';

/// Excepción de dominio para errores de autenticación con mensajes claros en español.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Servicio encargado de gestionar la autenticación con Firebase Auth.
class AuthService {
  AuthService({FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;

  /// Stream reactivo que emite los cambios en el estado de la sesión.
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  /// Usuario autenticado actualmente, o `null` si no existe sesión activa.
  User? get currentUser => _firebaseAuth.currentUser;

  /// Inicia sesión con correo electrónico y contraseña.
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e.code));
    } catch (_) {
      throw const AuthException(
        'Ocurrió un error inesperado al iniciar sesión. Inténtalo de nuevo.',
      );
    }
  }

  /// Registra un nuevo usuario y actualiza su nombre visible de jugador.
  Future<UserCredential> registerWithEmailAndPassword({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final cleanName = displayName.trim();
    if (cleanName.length < 3 || cleanName.length > 20) {
      throw const AuthException(
        'El nombre de jugador debe tener entre 3 y 20 caracteres.',
      );
    }

    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(cleanName);
        await user.reload();
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e.code));
    } catch (_) {
      throw const AuthException(
        'Ocurrió un error inesperado al crear la cuenta. Inténtalo de nuevo.',
      );
    }
  }

  /// Cierra la sesión actual del usuario.
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e.code));
    } catch (_) {
      throw const AuthException(
        'No se pudo cerrar la sesión. Inténtalo de nuevo.',
      );
    }
  }

  String _mapFirebaseError(String code) {
    switch (code) {
      case 'invalid-credential':
        return 'Las credenciales son incorrectas o han expirado.';
      case 'user-not-found':
        return 'No existe ninguna cuenta asociada a este correo.';
      case 'wrong-password':
        return 'La contraseña ingresada es incorrecta.';
      case 'email-already-in-use':
        return 'Este correo electrónico ya está registrado.';
      case 'weak-password':
        return 'La contraseña es demasiado débil. Usa al menos 6 caracteres.';
      case 'invalid-email':
        return 'El formato del correo electrónico no es válido.';
      case 'network-request-failed':
        return 'Sin conexión a internet. Verifica tu red e inténtalo de nuevo.';
      default:
        return 'No se pudo completar la autenticación. Verifica tus datos e inténtalo nuevamente.';
    }
  }
}
