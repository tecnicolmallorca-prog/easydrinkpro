import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Registro de usuario con email y contraseña
  Future<User?> register(String email, String password) async {
    try {
      print('Creando usuario con email: $email');
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      print('Usuario creado: ${result.user?.uid}');
      return result.user;
    } on FirebaseAuthException catch (e) {
      // Capturamos errores específicos de Firebase
      print('Error en register(): ${e.code} - ${e.message}');
      return null; // devolvemos null para que la UI lo maneje
    } catch (e) {
      // Capturamos cualquier otro error inesperado
      print('Error inesperado en register(): $e');
      return null;
    }
  }

  /// Inicio de sesión con email y contraseña
  Future<User?> login(String email, String password) async {
    try {
      print('Iniciando sesión con email: $email');
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      print('Sesión iniciada: ${result.user?.uid}');
      return result.user;
    } on FirebaseAuthException catch (e) {
      print('Error en login(): ${e.code} - ${e.message}');
      return null;
    } catch (e) {
      print('Error inesperado en login(): $e');
      return null;
    }
  }

  /// Cerrar sesión
  Future<void> logout() async {
    print('Cerrando sesión...');
    await _auth.signOut();
    print('Sesión cerrada');
  }

  /// Usuario actual
  User? get currentUser => _auth.currentUser;
}
