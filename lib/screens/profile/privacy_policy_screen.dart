// lib/screens/profile/privacy_policy_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.grey[800],
        title: Text(
          'Política de Privacidad',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.grey[800],
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Last updated
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue[100]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[600]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Última actualización: 15 de enero de 2024',
                      style: GoogleFonts.inter(
                        color: Colors.blue[800],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(),
            const SizedBox(height: 24),

            // Introduction
            _buildSection(
              title: '1. Introducción',
              content:
                  'Avaroa ("nosotros", "nuestro" o "la empresa") se compromete a proteger la privacidad de nuestros conductores ("usted" o "su"). Esta Política de Privacidad describe cómo recopilamos, usamos, almacenamos y protegemos su información personal cuando utiliza nuestra aplicación móvil y servicios relacionados.',
            ),

            _buildSection(
              title: '2. Información que Recopilamos',
              content: '''Recopilamos los siguientes tipos de información:

• Información personal: nombre, correo electrónico, número de teléfono, dirección, fecha de nacimiento, fotografía de perfil.

• Información del vehículo: tipo, modelo, año, placa, color, capacidad de carga.

• Documentos: licencia de conducir, seguro vehicular, antecedentes penales, documentos de identidad.

• Información de ubicación: datos de GPS en tiempo real durante los envíos activos.

• Información financiera: datos bancarios para pagos, historial de transacciones, comisiones.

• Información del dispositivo: modelo del teléfono, sistema operativo, versión de la app.''',
            ),

            _buildSection(
              title: '3. Cómo Usamos su Información',
              content: '''Utilizamos su información para:

• Verificar su identidad y elegibilidad como conductor.
• Procesar y gestionar solicitudes de envío.
• Calcular tarifas y procesar pagos.
• Comunicarnos con usted sobre envíos, pagos y actualizaciones.
• Mejorar nuestros servicios y desarrollar nuevas funcionalidades.
• Cumplir con obligaciones legales y regulatorias.
• Prevenir fraudes y garantizar la seguridad de la plataforma.''',
            ),

            _buildSection(
              title: '4. Compartir Información',
              content: '''Podemos compartir su información con:

• Clientes: nombre, foto de perfil, ubicación en tiempo real durante envíos, calificación.
• Proveedores de servicios: procesadores de pago, servicios de verificación de antecedentes, almacenamiento en la nube.
• Autoridades legales: cuando sea requerido por ley o para proteger nuestros derechos legales.

No vendemos su información personal a terceros con fines de marketing.''',
            ),

            _buildSection(
              title: '5. Seguridad de Datos',
              content:
                  '''Implementamos medidas de seguridad técnicas y organizativas para proteger su información:

• Encriptación SSL/TLS para transmisión de datos.
• Almacenamiento encriptado en servidores seguros.
• Acceso restringido a personal autorizado únicamente.
• Auditorías de seguridad regulares.
• Cumplimiento con estándares PCI DSS para datos de pago.

Sin embargo, ningún sistema es 100% seguro. Le recomendamos mantener su contraseña segura y no compartir sus credenciales.''',
            ),

            _buildSection(
              title: '6. Retención de Datos',
              content:
                  '''Conservamos su información personal durante el tiempo necesario para cumplir con los propósitos descritos en esta política:

• Datos de cuenta: mientras mantenga una cuenta activa.
• Datos de transacciones: 7 años para cumplimiento fiscal.
• Datos de ubicación: 90 días después de completar un envío.
• Documentos: 1 año después de la finalización de la relación contractual.

Puede solicitar la eliminación de sus datos en cualquier momento, sujeto a requisitos legales de retención.''',
            ),

            _buildSection(
              title: '7. Sus Derechos',
              content:
                  '''Usted tiene los siguientes derechos respecto a sus datos personales:

• Acceder a su información personal.
• Corregir datos inexactos o incompletos.
• Solicitar la eliminación de sus datos (derecho al olvido).
• Restringir u oponerse al procesamiento de sus datos.
• Solicitar la portabilidad de sus datos.
• Retirar su consentimiento en cualquier momento.

Para ejercer estos derechos, contacte a nuestro Oficial de Protección de Datos en privacidad@avaroa.com.''',
            ),

            _buildSection(
              title: '8. Cambios a esta Política',
              content:
                  'Podemos actualizar esta Política de Privacidad periódicamente. Le notificaremos sobre cambios significativos mediante la aplicación o correo electrónico. El uso continuado de nuestros servicios después de los cambios constituye su aceptación de la política actualizada.',
            ),

            _buildSection(
              title: '9. Contacto',
              content:
                  '''Si tiene preguntas o inquietudes sobre esta Política de Privacidad o el manejo de sus datos personales, contacte a:

Oficial de Protección de Datos
Correo: privacidad@avaroa.com
Teléfono: +591 7296-6196
Dirección: Av. Principal #123, La Paz, Bolivia

Tiempo de respuesta: 15 días hábiles.''',
            ),

            const SizedBox(height: 32),

            // Acceptance Button
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    '¿Acepta esta política de privacidad?',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[800],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: BorderSide(color: Colors.grey[300]!),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Rechazar',
                            style: GoogleFonts.inter(
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Política aceptada',
                                  style: GoogleFonts.inter(),
                                ),
                                backgroundColor: const Color(0xFF10B981),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7C3AED),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Aceptar',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 400.ms),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({required String title, required String content}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: Colors.grey[600],
              height: 1.8,
            ),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }
}
