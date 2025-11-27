import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final tratamientoController = TextEditingController();
  final nombreController = TextEditingController();
  final apellidoController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final auth = AuthService();
  final _formKey = GlobalKey<FormState>();
  bool acceptedTerms = false;
  bool isLoading = false;
  bool showPassword = false;
  bool showConfirmPassword = false;

  @override
  void dispose() {
    tratamientoController.dispose();
    nombreController.dispose();
    apellidoController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> register() async {
    // Validación sin async-gap
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    if (!acceptedTerms) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Debes aceptar los términos y condiciones')),
        );
      }
      return;
    }

    if (passwordController.text.trim() != confirmPasswordController.text.trim()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Las contraseñas no coinciden')),
        );
      }
      return;
    }

    setState(() => isLoading = true);

    try {
      // 1) Crear usuario en Firebase Auth
      final user = await auth.register(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      if (user != null && user.uid.isNotEmpty) {
        // 2) Guardar datos del organizador en Firestore
        final contract = {
          'tratamiento': tratamientoController.text.trim(),
          'nombre': nombreController.text.trim(),
          'apellido': apellidoController.text.trim(),
          'email': emailController.text.trim(),
          'fechaRegistro': Timestamp.now(),
          'aceptoTerminos': true,
          'contrato': 'El organizador acepta los términos y condiciones de EasyDrink Pro...',
        };

        try {
          await FirebaseFirestore.instance
              .collection('organizadores')
              .doc(user.uid)
              .set(contract);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No se pudieron guardar los datos en Firestore')),
            );
          }
        }

        // 3) Enviar correo de verificación
        try {
          await user.sendEmailVerification();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Se envió un correo de verificación. Revisa tu bandeja de entrada.'),
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No se pudo enviar el correo de verificación')),
            );
          }
        }

        // 4) Cerrar sesión y redirigir al login para que verifique y vuelva a entrar
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}

        if (mounted) {
          await showDialog(
            context: context,
            builder: (_) => AlertDialog(
              backgroundColor: Colors.black,
              title: const Text('Verificación enviada', style: TextStyle(color: Colors.white)),
              content: const SingleChildScrollView(
                child: Text(
                  'Te enviamos un email para verificar tu cuenta.\n\n'
                  '1) Abre el correo y pulsa el enlace de verificación.\n'
                  '2) Luego vuelve a iniciar sesión con tu email y contraseña.\n\n'
                  'Hasta verificar, algunas funciones estarán restringidas.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Entendido', style: TextStyle(color: Colors.pinkAccent)),
                ),
              ],
            ),
          );

          if (mounted) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (_) => false,
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error al crear usuario')),
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message = 'Este correo ya está registrado.';
          break;
        case 'invalid-email':
          message = 'Correo inválido.';
          break;
        case 'weak-password':
          message = 'La contraseña es muy débil.';
          break;
        default:
          message = 'Error en registro: ${e.message}';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error inesperado en el registro')),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(seconds: 2),
                  curve: Curves.easeInOut,
                  height: 100,
                  child: Image.asset('assets/logo.png'),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Registro Organizador',
                  style: TextStyle(fontSize: 24, color: Colors.pinkAccent),
                ),
                const SizedBox(height: 20),
                _buildTextField(tratamientoController, 'Tratamiento (Sr./Sra./Mx.)'),
                const SizedBox(height: 10),
                _buildTextField(nombreController, 'Nombre'),
                const SizedBox(height: 10),
                _buildTextField(apellidoController, 'Apellido'),
                const SizedBox(height: 10),
                _buildTextField(emailController, 'Email', icon: Icons.email, isEmail: true),
                const SizedBox(height: 10),
                _buildPasswordField(
                  passwordController,
                  'Contraseña',
                  showPassword,
                  () => setState(() => showPassword = !showPassword),
                ),
                const SizedBox(height: 10),
                _buildPasswordField(
                  confirmPasswordController,
                  'Repetir contraseña',
                  showConfirmPassword,
                  () => setState(() => showConfirmPassword = !showConfirmPassword),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: acceptedTerms,
                      onChanged: (val) => setState(() => acceptedTerms = val ?? false),
                      activeColor: Colors.pinkAccent,
                    ),
                    Expanded(
                      child: Wrap(
                        children: [
                          const Text('Acepto los ', style: TextStyle(color: Colors.white)),
                          GestureDetector(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (_) => AlertDialog(
                                  backgroundColor: Colors.black,
                                  title: const Text(
                                    'Términos y condiciones',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  content: const SingleChildScrollView(
                                    child: Text(
                                      'Al registrarte en EasyDrink Pro, aceptas:\n\n'
                                      '- El uso de la plataforma para gestión de eventos\n'
                                      '- La comisión por ticket vendido\n'
                                      '- La responsabilidad de los datos ingresados\n'
                                      '- La recepción de comunicaciones legales\n\n'
                                      'Este contrato queda firmado digitalmente al momento del registro.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Cerrar', style: TextStyle(color: Colors.pinkAccent)),
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: const Text(
                              'términos y condiciones',
                              style: TextStyle(
                                color: Colors.pinkAccent,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                isLoading
                    ? const CircularProgressIndicator(color: Colors.pinkAccent)
                    : ElevatedButton.icon(
                        onPressed: register,
                        icon: const Icon(Icons.person_add),
                        label: const Text('Registrarse'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.pinkAccent,
                          minimumSize: const Size(double.infinity, 50),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    IconData? icon,
    bool isEmail = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.text,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white),
        prefixIcon: icon != null ? Icon(icon, color: Colors.white) : null,
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.pinkAccent)),
      ),
      validator: (value) => value == null || value.isEmpty ? 'Campo requerido' : null,
    );
  }

  Widget _buildPasswordField(
    TextEditingController controller,
    String label,
    bool show,
    VoidCallback toggle,
  ) {
    return TextFormField(
      controller: controller,
      obscureText: !show,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white),
        prefixIcon: const Icon(Icons.lock, color: Colors.white),
        suffixIcon: IconButton(
          icon: Icon(show ? Icons.visibility_off : Icons.visibility, color: Colors.white),
          onPressed: toggle,
        ),
        enabledBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.white),
        ),
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.pinkAccent),
        ),
      ),
      validator: (value) => value == null || value.length < 6 ? 'Mínimo 6 caracteres' : null,
    );
  }
}
