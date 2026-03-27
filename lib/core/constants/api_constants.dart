// lib/core/constants/api_constants.dart
class ApiConstants {
  static const String baseUrl = 'http://deliveryavaroa.info/api';

  // Auth
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String refreshToken = '/auth/refresh';

  // Registration (Your existing)
  static const String registerPersonal = '/auth/register/personal';
  static const String registerVehicle = '/auth/register/vehicle';
  static const String registerDocuments = '/auth/register/documents';
  static const String registerStatus = '/auth/register/status';

  // Forgot Password (New)
  static const String forgotPasswordSendOtp = '/auth/forgot-password/send-otp';
  static const String forgotPasswordVerifyOtp =
      '/auth/forgot-password/verify-otp';
  static const String forgotPasswordReset = '/auth/forgot-password/reset';
  static const String forgotPasswordResendOtp =
      '/auth/forgot-password/resend-otp';

  // Driver (Your existing)
  static const String driverProfile = '/driver/profile';
  static const String driverAvailability = '/driver/availability';
  static const String driverDocuments = '/driver/documents';
}
