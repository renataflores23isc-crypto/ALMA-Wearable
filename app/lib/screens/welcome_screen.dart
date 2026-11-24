import 'package:flutter/material.dart';

import '../services/session_service.dart';
import '../theme/app_theme.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.sessionService});

  final SessionService sessionService;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _caregiverName = TextEditingController();
  final _caregiverPhone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _adultName = TextEditingController();
  final _adultPhone = TextEditingController();
  final _birthDate = TextEditingController();

  bool _isLogin = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  DateTime? _selectedDate;
  String? _submitError;

  @override
  void dispose() {
    _caregiverName.dispose();
    _caregiverPhone.dispose();
    _email.dispose();
    _password.dispose();
    _adultName.dispose();
    _adultPhone.dispose();
    _birthDate.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFecha() async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime(today.year - 70, today.month, 1),
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: 'Fecha de nacimiento (opcional)',
    );
    if (date == null || !mounted) return;
    setState(() {
      _selectedDate = date;
      _birthDate.text =
          '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}';
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitError = null;
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
    });
    try {
      if (_isLogin) {
        await widget.sessionService.iniciarSesion(
          correo: _email.text.trim(),
          password: _password.text,
        );
      } else {
        final date = _selectedDate;
        await widget.sessionService.registrar(
          nombreCuidador: _caregiverName.text.trim(),
          telefonoCuidador: _caregiverPhone.text.trim(),
          correo: _email.text.trim(),
          password: _password.text,
          nombreAdulto: _adultName.text.trim(),
          fechaNacimiento: date == null
              ? null
              : '${date.year.toString().padLeft(4, '0')}-'
                    '${date.month.toString().padLeft(2, '0')}-'
                    '${date.day.toString().padLeft(2, '0')}',
          telefonoAdulto: _adultPhone.text.trim().isEmpty
              ? null
              : _adultPhone.text.trim(),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitError =
              widget.sessionService.error ??
              'No se pudo completar el registro. Revisa los datos e inténtalo '
                  'de nuevo.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  String? _validName(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return 'Escribe el nombre $label.';
    }
    if (value.trim().length > 150) {
      return 'El nombre es demasiado largo.';
    }
    return null;
  }

  String? _validPhone(String? value, {required bool isRequired}) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) {
      return isRequired ? 'Escribe el teléfono del cuidador.' : null;
    }
    final normalized = phone.replaceAll(RegExp(r'[\s().-]'), '');
    if (!RegExp(r'^\+?\d{7,15}$').hasMatch(normalized)) {
      return 'Escribe un teléfono válido con código de país.';
    }
    return null;
  }

  String? _validEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'El correo es obligatorio para la cuenta.';
    if (email.length > 150 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Escribe un correo electrónico válido.';
    }
    return null;
  }

  String? _validPassword(String? value) {
    if (value == null || value.isEmpty) return 'Escribe tu contraseña.';
    if (!_isLogin && value.length < 8) {
      return 'Usa al menos 8 caracteres.';
    }
    if (!_isLogin && value.length > 72) {
      return 'La contraseña no puede superar 72 caracteres.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: screenWidth > 600 ? 520 : double.infinity,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.asset(
                      'assets/alma_logo.png',
                      width: 76,
                      height: 54,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.favorite,
                        color: Color(0xFFFF7185),
                        size: 44,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isLogin ? 'Qué gusto verte' : 'Bienvenido a ALMA',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isLogin ? 'Inicia sesión para consultar tu perfil.' : 'Registra al cuidador y a la persona que acompañará ALMA.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (!_isLogin) ...[
                      _section(
                        title: 'Cuidador o responsable',
                        icon: Icons.shield_outlined,
                        children: [
                          _textField(
                            controller: _caregiverName,
                            label: 'Nombre completo',
                            textCapitalization: TextCapitalization.words,
                            validator: (value) =>
                                _validName(value, 'del cuidador'),
                          ),
                          const SizedBox(height: 14),
                          _textField(
                            controller: _caregiverPhone,
                            label: 'Teléfono del cuidador',
                            hint: '+52 55 1234 5678',
                            keyboardType: TextInputType.phone,
                            validator: (value) =>
                                _validPhone(value, isRequired: true),
                          ),
                          const SizedBox(height: 14),
                          _textField(
                            controller: _email,
                            label: 'Correo electrónico',
                            keyboardType: TextInputType.emailAddress,
                            validator: _validEmail,
                          ),
                          const SizedBox(height: 14),
                          _passwordField(),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _section(
                        title: 'Adulto mayor',
                        icon: Icons.person_outline,
                        children: [
                          _textField(
                            controller: _adultName,
                            label: 'Nombre completo',
                            textCapitalization: TextCapitalization.words,
                            validator: (value) =>
                                _validName(value, 'del adulto mayor'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _birthDate,
                            readOnly: true,
                            onTap: _seleccionarFecha,
                            style: const TextStyle(fontSize: 16),
                            decoration: _decoration(
                              label: 'Fecha de nacimiento (opcional)',
                              hint: 'Seleccionar fecha',
                              suffixIcon: const Icon(Icons.calendar_today),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _textField(
                            controller: _adultPhone,
                            label: 'Teléfono de contacto (opcional)',
                            keyboardType: TextInputType.phone,
                            validator: (value) =>
                                _validPhone(value, isRequired: false),
                          ),
                        ],
                      ),
                    ] else ...[
                      _section(
                        title: 'Iniciar sesión',
                        icon: Icons.lock_outline,
                        children: [
                          _textField(
                            controller: _email,
                            label: 'Correo electrónico',
                            keyboardType: TextInputType.emailAddress,
                            validator: _validEmail,
                          ),
                          const SizedBox(height: 14),
                          _passwordField(),
                        ],
                      ),
                    ],
                    if (_submitError != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.danger.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.danger.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _submitError!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppTheme.primary.withValues(
                            alpha: 0.55,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text(
                                _isLogin ? 'Iniciar sesión' : 'Crear cuenta',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () {
                              setState(() {
                                _isLogin = !_isLogin;
                                _submitError = null;
                              });
                            },
                      child: Text(
                        _isLogin
                            ? '¿Primera vez? Registrar cuidador y adulto mayor'
                            : '¿Ya tienes una cuenta? Iniciar sesión',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tu contraseña se envía al servidor para almacenarse '
                      'protegida; nunca se guarda en el teléfono.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFFFF7185), size: 21),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction: TextInputAction.next,
      validator: validator,
      style: const TextStyle(fontSize: 16),
      decoration: _decoration(label: label, hint: hint),
    );
  }

  Widget _passwordField() {
    return TextFormField(
      controller: _password,
      obscureText: _obscurePassword,
      textInputAction: _isLogin ? TextInputAction.done : TextInputAction.next,
      validator: _validPassword,
      style: const TextStyle(fontSize: 16),
      decoration: _decoration(
        label: 'Contraseña',
        suffixIcon: IconButton(
          tooltip: _obscurePassword
              ? 'Mostrar contraseña'
              : 'Ocultar contraseña',
          onPressed: () {
            setState(() {
              _obscurePassword = !_obscurePassword;
            });
          },
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration({
    required String label,
    String? hint,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppTheme.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.border),
      ),
      errorMaxLines: 2,
    );
  }
}
