// lib/core/constants/api_constants.dart
class ApiConstants {
  static const String baseUrl = 'https://deliveryavaroa.info/api';

  // Auth endpoints
  static const String registerPersonal = '/auth/register/personal';
  static const String registerVehicle = '/auth/register/vehicle';
  static const String registerDocuments = '/auth/register/documents';
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';

  // Driver endpoints
  static const String driverProfile = '/driver/profile';
  static const String driverAvailability = '/driver/availability';
  static const String driverDocuments = '/driver/documents';
}
