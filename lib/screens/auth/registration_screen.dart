import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/file_picker_helper.dart';
import '../../providers/registration_provider.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_textfield.dart';
import 'verification_pending_screen.dart';

class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _pageController = PageController();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _passwordController;
  late final TextEditingController _plateController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _colorController;

  // Validation state for real-time feedback
  bool _isNameValid = false;
  bool _isEmailValid = false;
  bool _isPhoneValid = false;
  bool _isPasswordValid = false;
  String? _passwordError;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    final state = ref.read(registrationProvider);

    _nameController = TextEditingController(text: state.fullName);
    _emailController = TextEditingController(text: state.email);
    _phoneController = TextEditingController(text: state.phone);
    _passwordController = TextEditingController(text: state.password);
    _plateController = TextEditingController(text: state.licensePlate);
    _modelController = TextEditingController(text: state.vehicleModel);
    _yearController = TextEditingController(text: state.vehicleYear);
    _colorController = TextEditingController(text: state.vehicleColor);

    _nameController.addListener(() => _validateName(_nameController.text));
    _emailController.addListener(() => _validateEmail(_emailController.text));
    _phoneController.addListener(() => _validatePhone(_phoneController.text));
    _passwordController
        .addListener(() => _validatePassword(_passwordController.text));
  }

  void _validateName(String value) {
    setState(() {
      _isNameValid = value.trim().length >= 3;
    });
  }

  void _validateEmail(String value) {
    setState(() {
      final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
      _isEmailValid = value.isNotEmpty && emailRegex.hasMatch(value);
    });
  }

  void _validatePhone(String value) {
    setState(() {
      if (value.isEmpty) {
        _isPhoneValid = false;
        _phoneError = null;
      } else if (value.length < 8) {
        _isPhoneValid = false;
        _phoneError = 'El teléfono debe tener al menos 8 dígitos';
      } else if (value.length > 20) {
        _isPhoneValid = false;
        _phoneError = 'El teléfono no debe exceder 20 dígitos';
      } else {
        _isPhoneValid = true;
        _phoneError = null;
      }
    });
  }

  void _validatePassword(String value) {
    setState(() {
      if (value.isEmpty) {
        _isPasswordValid = false;
        _passwordError = null;
      } else if (value.length < 8) {
        _isPasswordValid = false;
        _passwordError = 'La contraseña debe tener al menos 8 caracteres';
      } else {
        _isPasswordValid = true;
        _passwordError = null;
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _plateController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registrationProvider);
    final notifier = ref.read(registrationProvider.notifier);

    ref.listen(registrationProvider, (previous, next) {
      if (next.isSubmitted && !next.isLoading) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const VerificationPendingScreen()),
        );
      }

      if (next.error != null && next.error != previous?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
        notifier.clearError();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.light,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.dark),
          onPressed: () {
            if (state.currentStep == 0) {
              Navigator.pop(context);
            } else {
              _pageController.previousPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            }
          },
        ),
        title: Text(
          'Registro de Conductor',
          style: GoogleFonts.inter(
            color: AppColors.dark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                _buildStepIndicator(
                    0, 'Personal', Icons.person_outline, state, notifier),
                _buildStepLine(0, state),
                _buildStepIndicator(
                    1, 'Vehículo', Icons.local_shipping, state, notifier),
                _buildStepLine(1, state),
                _buildStepIndicator(
                    2, 'Documentos', Icons.folder_open, state, notifier),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) => notifier.goToStep(index),
              children: [
                _buildPersonalInfoPage(state, notifier),
                _buildVehicleInfoPage(state, notifier),
                _buildDocumentsPage(state, notifier),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int step, String label, IconData icon,
      RegistrationState state, RegistrationNotifier notifier) {
    final isActive = state.currentStep >= step;
    final isCurrent = state.currentStep == step;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (step < state.currentStep) {
            notifier.goToStep(step);
            _pageController.jumpToPage(step);
          }
        },
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isActive ? AppColors.primary : AppColors.light,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isActive ? AppColors.primary : AppColors.surface,
                  width: 2,
                ),
                boxShadow: isCurrent
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withOpacity(0.3),
                            blurRadius: 8,
                            spreadRadius: 2)
                      ]
                    : null,
              ),
              child: Icon(icon,
                  color: isActive ? AppColors.white : AppColors.surface),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                color: isActive ? AppColors.primary : AppColors.surface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepLine(int step, RegistrationState state) {
    return Container(
      width: 40,
      height: 2,
      color: state.currentStep > step
          ? AppColors.primary
          : AppColors.surface.withOpacity(0.3),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 1: PERSONAL INFO — ENHANCED VALIDATION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildPersonalInfoPage(
      RegistrationState state, RegistrationNotifier notifier) {
    final canContinue =
        _isNameValid && _isEmailValid && _isPhoneValid && _isPasswordValid;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Información Personal',
            style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.dark),
          ),
          const SizedBox(height: 8),
          Text(
            'Complete sus datos básicos para crear la cuenta',
            style: GoogleFonts.inter(color: AppColors.surface),
          ),
          const SizedBox(height: 24),

          // Full Name Field
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Nombre Completo *',
                hint: 'Ej: Juan Pérez López',
                controller: _nameController,
                prefixIcon: Icons.person_outline,
                errorText: state.fieldErrors.getError('full_name'),
                onChanged: (value) {
                  notifier.setFullName(value);
                  _validateName(value);
                },
              ),
              if (_nameController.text.isNotEmpty && !_isNameValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Text(
                    'El nombre debe tener al menos 3 caracteres',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Email Field
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Correo Electrónico *',
                hint: 'ejemplo@email.com',
                controller: _emailController,
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                errorText: state.fieldErrors.getError('email'),
                onChanged: (value) {
                  notifier.setEmail(value);
                  _validateEmail(value);
                },
              ),
              if (_emailController.text.isNotEmpty && !_isEmailValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Text(
                    'Ingrese un correo electrónico válido (ejemplo@dominio.com)',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Phone Field with real-time validation
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Teléfono *',
                hint: '70000000 (8-20 dígitos)',
                controller: _phoneController,
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: _phoneError ?? state.fieldErrors.getError('phone'),
                onChanged: (value) {
                  notifier.setPhone(value);
                  _validatePhone(value);
                },
              ),
              if (_phoneController.text.isNotEmpty && _isPhoneValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle,
                          size: 14, color: AppColors.success),
                      const SizedBox(width: 4),
                      Text(
                        'Número válido',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // ENHANCED: Password Field with requirements checklist
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Contraseña *',
                hint: 'Mínimo 8 caracteres',
                controller: _passwordController,
                prefixIcon: Icons.lock_outline,
                obscureText: true,
                errorText:
                    _passwordError ?? state.fieldErrors.getError('password'),
                onChanged: (value) {
                  notifier.setPassword(value);
                  _validatePassword(value);
                },
              ),
              const SizedBox(height: 12),
              // Password requirements checklist
              _buildPasswordRequirements(_passwordController.text),
              if ((_passwordController.text.isNotEmpty &&
                      _passwordController.text.length < 8) ||
                  state.fieldErrors.getError('password') != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 12),
                  child: Text(
                    state.fieldErrors.getError('password') ??
                        '⚠️ La contraseña es muy corta. Debe tener al menos 8 caracteres.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 32),

          CustomButton(
            text: state.isLoading ? 'Procesando...' : 'Continuar',
            onPressed: (state.isLoading || !canContinue)
                ? null
                : () async {
                    final success = await notifier.submitPersonalInfo();
                    if (success && mounted) {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    }
                  },
            isLoading: state.isLoading,
          ),

          if (!canContinue && _hasAnyInput())
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: AppColors.danger, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Complete todos los campos correctamente para continuar',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ENHANCED: Widget que muestra checklist de requisitos de contraseña
  Widget _buildPasswordRequirements(String password) {
    final hasMinLength = password.length >= 8;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surface.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Requisitos de la contraseña:',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          _buildRequirementRow(
            icon: hasMinLength
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: hasMinLength ? AppColors.success : AppColors.surface,
            text: 'Mínimo 8 caracteres',
          ),
        ],
      ),
    );
  }

  Widget _buildRequirementRow({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  bool _hasAnyInput() {
    return _nameController.text.isNotEmpty ||
        _emailController.text.isNotEmpty ||
        _phoneController.text.isNotEmpty ||
        _passwordController.text.isNotEmpty;
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 2: VEHICLE INFO — ENHANCED VALIDATION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildVehicleInfoPage(
      RegistrationState state, RegistrationNotifier notifier) {
    final vehicleTypes = [
      'moto',
      'automovil',
      'minivan',
      'camioneta',
      'torito',
      'bicicleta',
    ];

    final vehicleDisplayNames = {
      'moto': '🛵 Moto',
      'automovil': '🚗 Automóvil',
      'minivan': '🚐 Minivan',
      'camioneta': '🚛 Camioneta',
      'torito': '🛺 Torito (Moto con sidecar)',
      'bicicleta': '🚲 Bicicleta',
    };

    final vehicleDescriptions = {
      'moto': 'Rápida y económica — paquetes pequeños, mensajería',
      'automovil': 'Paquetes medianos — sedan, hatchback, viajes urbanos',
      'minivan': 'Varios paquetes o carga mediana — ideal para grupos',
      'camioneta': 'Mudanzas o cargas grandes — hasta 1500kg',
      'torito': 'Tres ruedas — ideal para zonas cerradas, carga hasta 80kg',
      'bicicleta': 'Ecológica — entregas de corta distancia, documentos',
    };

    final vehicleCapacity = {
      'moto': '50 kg / 0.20 m³',
      'automovil': '300 kg / 2.00 m³',
      'minivan': '600 kg / 4.00 m³',
      'camioneta': '1500 kg / 10.00 m³',
      'torito': '80 kg / 0.50 m³',
      'bicicleta': '20 kg / 0.10 m³',
    };

    final isPlateValid = _plateController.text.trim().isNotEmpty;
    final isModelValid = _modelController.text.trim().isNotEmpty;
    final isYearValid = _validateYear(_yearController.text);
    final isColorValid = _colorController.text.trim().isNotEmpty;
    final isVehicleTypeValid = state.vehicleType.isNotEmpty;

    final canContinue = isVehicleTypeValid &&
        isPlateValid &&
        isModelValid &&
        isYearValid &&
        isColorValid;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Información del Vehículo',
            style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.dark),
          ),
          const SizedBox(height: 8),
          Text(
            'Seleccione la categoría que coincide con el servicio que ofrecerá',
            style: GoogleFonts.inter(color: AppColors.surface),
          ),
          const SizedBox(height: 24),

          _buildFieldLabel('Tipo de Vehículo *'),
          const SizedBox(height: 8),
          _buildVehicleTypeDropdown(
            state,
            notifier,
            vehicleTypes,
            vehicleDisplayNames,
            vehicleDescriptions,
            vehicleCapacity,
          ),
          const SizedBox(height: 16),

          // License Plate
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Placa del Vehículo *',
                hint: 'ABC-1234',
                controller: _plateController,
                prefixIcon: Icons.confirmation_number_outlined,
                textCapitalization: TextCapitalization.characters,
                errorText: state.fieldErrors.getError('license_plate'),
                onChanged: notifier.setLicensePlate,
              ),
              if (_plateController.text.isNotEmpty && !isPlateValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Text(
                    'La placa es requerida',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppColors.danger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Vehicle Model
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Modelo del Vehículo *',
                hint: 'Ej: Toyota Hilux',
                controller: _modelController,
                prefixIcon: Icons.directions_car_outlined,
                errorText: state.fieldErrors.getError('vehicle_model'),
                onChanged: notifier.setVehicleModel,
              ),
              if (_modelController.text.isNotEmpty && !isModelValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Text(
                    'El modelo es requerido',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppColors.danger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Vehicle Year with validation
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Año del Vehículo *',
                hint: '1990 - ${DateTime.now().year + 1}',
                controller: _yearController,
                prefixIcon: Icons.calendar_today_outlined,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                errorText: state.fieldErrors.getError('vehicle_year'),
                onChanged: (value) {
                  notifier.setVehicleYear(value);
                  setState(() {});
                },
              ),
              if (_yearController.text.isNotEmpty && !isYearValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Text(
                    _getYearErrorMessage(_yearController.text),
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppColors.danger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Vehicle Color
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                label: 'Color del Vehículo *',
                hint: 'Ej: Rojo, Azul, Gris, Blanco',
                controller: _colorController,
                prefixIcon: Icons.color_lens_outlined,
                textCapitalization: TextCapitalization.words,
                errorText: state.fieldErrors.getError('vehicle_color'),
                onChanged: notifier.setVehicleColor,
              ),
              if (_colorController.text.isNotEmpty && !isColorValid)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 12),
                  child: Text(
                    'El color es requerido',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppColors.danger),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 32),

          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'Atrás',
                  onPressed: () {
                    _pageController.previousPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  },
                  isOutlined: true,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomButton(
                  text: state.isLoading ? 'Procesando...' : 'Continuar',
                  onPressed: (state.isLoading || !canContinue)
                      ? null
                      : () async {
                          final success = await notifier.submitVehicleInfo();
                          if (success && mounted) {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          }
                        },
                  isLoading: state.isLoading,
                ),
              ),
            ],
          ),

          if (!canContinue && _hasVehicleInput())
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: AppColors.danger, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Complete todos los campos del vehículo correctamente',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool _hasVehicleInput() {
    return _plateController.text.isNotEmpty ||
        _modelController.text.isNotEmpty ||
        _yearController.text.isNotEmpty ||
        _colorController.text.isNotEmpty;
  }

  bool _validateYear(String yearStr) {
    if (yearStr.isEmpty) return false;
    final year = int.tryParse(yearStr);
    if (year == null) return false;
    final currentYear = DateTime.now().year;
    return year >= 1990 && year <= currentYear + 1;
  }

  String _getYearErrorMessage(String yearStr) {
    final year = int.tryParse(yearStr);
    if (year == null) return 'Ingrese un año válido (solo números)';
    if (year < 1990) return 'El año debe ser 1990 o posterior';
    if (year > DateTime.now().year + 1) {
      return 'El año no puede ser mayor a ${DateTime.now().year + 1}';
    }
    return 'Año no válido';
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 3: DOCUMENTS — ENHANCED FILE VALIDATION
  // ═══════════════════════════════════════════════════════════════
  Widget _buildDocumentsPage(
      RegistrationState state, RegistrationNotifier notifier) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Documentos Requeridos',
            style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.dark),
          ),
          const SizedBox(height: 8),
          Text(
            'Suba fotos claras de sus documentos desde la cámara o galería',
            style: GoogleFonts.inter(color: AppColors.surface),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.amber.shade800),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Requisitos: Formatos JPG, PNG o PDF. Tamaño máximo: 10MB por archivo',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.amber.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 1. ID Card Front
          _buildDocumentCard(
            title: 'Carnet de Identidad - Anverso',
            subtitle: 'Foto clara del frente de su CI',
            icon: Icons.credit_card_outlined,
            file: state.idCardFront,
            fieldError: state.fieldErrors.getError('id_card_front'),
            onPick: (source) =>
                _pickDocument(notifier.setIdCardFront, source, 'id_card_front'),
            onRemove: () => notifier.setIdCardFront(null),
            onPreview: state.idCardFront != null
                ? () => _showPreview(
                    context, state.idCardFront!, 'Carnet - Anverso')
                : null,
          ),
          const SizedBox(height: 16),

          // 2. ID Card Back
          _buildDocumentCard(
            title: 'Carnet de Identidad - Reverso',
            subtitle: 'Foto clara de la parte de atrás de su CI',
            icon: Icons.credit_card_outlined,
            file: state.idCardBack,
            fieldError: state.fieldErrors.getError('id_card_back'),
            onPick: (source) =>
                _pickDocument(notifier.setIdCardBack, source, 'id_card_back'),
            onRemove: () => notifier.setIdCardBack(null),
            onPreview: state.idCardBack != null
                ? () =>
                    _showPreview(context, state.idCardBack!, 'Carnet - Reverso')
                : null,
          ),
          const SizedBox(height: 16),

          // 3. License Front
          _buildDocumentCard(
            title: 'Licencia de Conducir - Anverso',
            subtitle: 'Foto clara del frente de su licencia',
            icon: Icons.contact_page_outlined,
            file: state.driversLicenseFront,
            fieldError: state.fieldErrors.getError('drivers_license_front'),
            onPick: (source) => _pickDocument(notifier.setDriversLicenseFront,
                source, 'drivers_license_front'),
            onRemove: () => notifier.setDriversLicenseFront(null),
            onPreview: state.driversLicenseFront != null
                ? () => _showPreview(
                    context, state.driversLicenseFront!, 'Licencia - Anverso')
                : null,
          ),
          const SizedBox(height: 16),

          // 4. License Back
          _buildDocumentCard(
            title: 'Licencia de Conducir - Reverso',
            subtitle: 'Foto clara de la parte de atrás de su licencia',
            icon: Icons.contact_page_outlined,
            file: state.driversLicenseBack,
            fieldError: state.fieldErrors.getError('drivers_license_back'),
            onPick: (source) => _pickDocument(
                notifier.setDriversLicenseBack, source, 'drivers_license_back'),
            onRemove: () => notifier.setDriversLicenseBack(null),
            onPreview: state.driversLicenseBack != null
                ? () => _showPreview(
                    context, state.driversLicenseBack!, 'Licencia - Reverso')
                : null,
          ),
          const SizedBox(height: 16),

          // 5. RUAT
          _buildDocumentCard(
            title: 'RUAT',
            subtitle: 'Registro Único de Automotor',
            icon: Icons.article_outlined,
            file: state.ruat,
            fieldError: state.fieldErrors.getError('ruat'),
            onPick: (source) => _pickDocument(notifier.setRuat, source, 'ruat'),
            onRemove: () => notifier.setRuat(null),
            onPreview: state.ruat != null
                ? () => _showPreview(context, state.ruat!, 'RUAT')
                : null,
          ),
          const SizedBox(height: 16),

          // 6. SOAT
          _buildDocumentCard(
            title: 'SOAT',
            subtitle: 'Seguro Obligatorio de Accidentes de Tránsito',
            icon: Icons.fact_check_outlined,
            file: state.soat,
            fieldError: state.fieldErrors.getError('soat'),
            onPick: (source) => _pickDocument(notifier.setSoat, source, 'soat'),
            onRemove: () => notifier.setSoat(null),
            onPreview: state.soat != null
                ? () => _showPreview(context, state.soat!, 'SOAT')
                : null,
          ),
          const SizedBox(height: 16),

          // 7. Insurance Certificate
          _buildDocumentCard(
            title: 'Seguro Vehicular',
            subtitle: 'Póliza de seguro vigente',
            icon: Icons.shield_outlined,
            file: state.insuranceCertificate,
            fieldError: state.fieldErrors.getError('insurance_certificate'),
            onPick: (source) => _pickDocument(notifier.setInsuranceCertificate,
                source, 'insurance_certificate'),
            onRemove: () => notifier.setInsuranceCertificate(null),
            onPreview: state.insuranceCertificate != null
                ? () => _showPreview(
                    context, state.insuranceCertificate!, 'Seguro Vehicular')
                : null,
          ),
          const SizedBox(height: 32),

          // ENHANCED: Document completion status with specific missing list
          if (!state.areDocumentsComplete)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: AppColors.danger),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _getMissingDocumentsMessage(state),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'Atrás',
                  onPressed: () {
                    _pageController.previousPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  },
                  isOutlined: true,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomButton(
                  text: state.isLoading ? 'Enviando...' : 'Enviar Solicitud',
                  onPressed: state.areDocumentsComplete && !state.isLoading
                      ? () => notifier.submitRegistration()
                      : null,
                  isLoading: state.isLoading,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ENHANCED: Lista específica de documentos faltantes
  String _getMissingDocumentsMessage(RegistrationState state) {
    final missing = <String>[];
    if (state.idCardFront == null) missing.add('Carnet anverso');
    if (state.idCardBack == null) missing.add('Carnet reverso');
    if (state.driversLicenseFront == null) missing.add('Licencia anverso');
    if (state.driversLicenseBack == null) missing.add('Licencia reverso');
    if (state.ruat == null) missing.add('RUAT');
    if (state.soat == null) missing.add('SOAT');
    if (state.insuranceCertificate == null) missing.add('Seguro');

    if (missing.isEmpty) return 'Verifique los documentos cargados';
    if (missing.length == 1) return 'Falta: ${missing.first}';
    return 'Faltan ${missing.length} documentos: ${missing.join(', ')}';
  }

  // ═══════════════════════════════════════════════════════════════
  // HELPER WIDGETS
  // ═══════════════════════════════════════════════════════════════

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.dark,
      ),
    );
  }

  Widget _buildVehicleTypeDropdown(
    RegistrationState state,
    RegistrationNotifier notifier,
    List<String> types,
    Map<String, String> displayNames,
    Map<String, String> descriptions,
    Map<String, String> capacity,
  ) {
    final hasError = state.fieldErrors.getError('vehicle_type') != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasError
                  ? AppColors.danger
                  : AppColors.surface.withOpacity(0.2),
              width: hasError ? 2 : 1,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: state.vehicleType.isEmpty ? null : state.vehicleType,
              hint: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Seleccione tipo de vehículo',
                  style: GoogleFonts.inter(color: AppColors.surface),
                ),
              ),
              isExpanded: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              borderRadius: BorderRadius.circular(12),
              items: types.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayNames[type] ?? type,
                        style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        descriptions[type] ?? '',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.surface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Capacidad: ${capacity[type] ?? "—"}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (value) => notifier.setVehicleType(value ?? ''),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 14, color: AppColors.danger),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    state.fieldErrors.getError('vehicle_type')!,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.primary, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'El tipo de vehículo determina qué servicios puede ofrecer y las tarifas aplicables.',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required File? file,
    String? fieldError,
    required Function(FileSource) onPick,
    required VoidCallback onRemove,
    VoidCallback? onPreview,
  }) {
    final hasFile = file != null && file.path.isNotEmpty;
    final hasError = fieldError != null;

    // ENHANCED: Validación client-side de tipo y tamaño
    String? clientError;
    bool isFileTooLarge = false;
    bool isFileTypeInvalid = false;

    if (hasFile) {
      try {
        final size = file.lengthSync();
        if (size > 10 * 1024 * 1024) {
          isFileTooLarge = true;
          clientError = 'Excede 10MB máximo';
        }
        final ext = file.path.split('.').last.toLowerCase();
        if (!['jpg', 'jpeg', 'png', 'pdf'].contains(ext)) {
          isFileTypeInvalid = true;
          clientError = 'Formato no válido. Use JPG, PNG o PDF';
        }
      } catch (_) {
        clientError = 'No se pudo leer el archivo';
      }
    }

    final showError = hasError || clientError != null;
    final errorText = fieldError ?? clientError;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: showError
            ? AppColors.danger.withOpacity(0.05)
            : hasFile
                ? AppColors.success.withOpacity(0.05)
                : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: showError
              ? AppColors.danger
              : hasFile
                  ? AppColors.success
                  : AppColors.surface.withOpacity(0.2),
          width: showError || hasFile ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: showError
                      ? AppColors.danger.withOpacity(0.1)
                      : hasFile
                          ? AppColors.success.withOpacity(0.1)
                          : AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  showError
                      ? Icons.error_outline
                      : hasFile
                          ? Icons.check_circle
                          : icon,
                  color: showError
                      ? AppColors.danger
                      : hasFile
                          ? AppColors.success
                          : AppColors.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: showError
                            ? AppColors.danger
                            : hasFile
                                ? AppColors.success
                                : AppColors.dark,
                      ),
                    ),
                    Text(
                      showError
                          ? errorText!
                          : hasFile
                              ? 'Documento cargado correctamente'
                              : subtitle,
                      style: GoogleFonts.inter(
                        color: showError
                            ? AppColors.danger
                            : hasFile
                                ? AppColors.success
                                : AppColors.surface,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasFile) ...[
                if (onPreview != null)
                  IconButton(
                    onPressed: onPreview,
                    icon:
                        const Icon(Icons.visibility, color: AppColors.primary),
                    tooltip: 'Ver documento',
                  ),
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.close, color: AppColors.danger),
                  tooltip: 'Eliminar',
                ),
              ] else
                PopupMenuButton<FileSource>(
                  onSelected: onPick,
                  offset: const Offset(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.add_photo_alternate,
                      color: AppColors.primary,
                    ),
                  ),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: FileSource.camera,
                      child: Row(
                        children: [
                          const Icon(Icons.camera_alt,
                              color: AppColors.primary),
                          const SizedBox(width: 12),
                          Text(
                            'Tomar foto',
                            style: GoogleFonts.inter(
                              color: AppColors.dark,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: FileSource.gallery,
                      child: Row(
                        children: [
                          const Icon(Icons.photo_library,
                              color: AppColors.primary),
                          const SizedBox(width: 12),
                          Text(
                            'Galería',
                            style: GoogleFonts.inter(
                              color: AppColors.dark,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          // ENHANCED: Mostrar error específico del archivo debajo
          if (showError && !hasFile) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: AppColors.danger, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      errorText!,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasFile && (isFileTooLarge || isFileTypeInvalid)) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: AppColors.danger, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      clientError!,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasFile && !(isFileTooLarge || isFileTypeInvalid)) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: onPreview,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  file!,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 120,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.broken_image,
                                color: Colors.grey[400], size: 40),
                            const SizedBox(height: 8),
                            Text(
                              'No se puede previsualizar',
                              style: GoogleFonts.inter(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _formatFileSize(file.lengthSync()),
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.surface,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showPreview(BuildContext context, File file, String title) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.file(
                    file,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 16),
                            Text(
                              'Error al cargar imagen',
                              style: GoogleFonts.inter(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.image, color: Colors.grey[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        file.path.split('/').last,
                        style: GoogleFonts.inter(
                          color: Colors.grey[600],
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      _formatFileSize(file.lengthSync()),
                      style: GoogleFonts.inter(
                        color: Colors.grey[600],
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ENHANCED: Validación de tipo de archivo además de tamaño
  Future<void> _pickDocument(
      Function(File?) onPicked, FileSource source, String fieldName) async {
    final picked = await FilePickerHelper.pickFile(source: source);
    if (picked != null) {
      final file = File(picked.path);
      final ext = file.path.split('.').last.toLowerCase();
      final allowed = ['jpg', 'jpeg', 'png', 'pdf'];

      // Validar formato
      if (!allowed.contains(ext)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Formato no válido. Use JPG, PNG o PDF.',
                style: GoogleFonts.inter(),
              ),
              backgroundColor: AppColors.danger,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Validar tamaño
      final size = file.lengthSync();
      if (size > 10 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'El archivo excede 10MB. Seleccione uno más pequeño.',
                style: GoogleFonts.inter(),
              ),
              backgroundColor: AppColors.danger,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      onPicked(file);
    }
  }
}
