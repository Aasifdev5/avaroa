class ApiConstants {
  static const String baseUrl = 'https://deliveryavaroa.info/api';

  // ==================== WEBSOCKET CONFIGURATION (UPDATED) ====================

  /// WebSocket Host - Must match your domain
  static const String websocketHost = 'deliveryavaroa.info';

  /// WebSocket Port - 443 for WSS (SSL/HTTPS)
  static const int websocketPort = 443;

  /// WebSocket App Key - From REVERB_APP_KEY
  static const String websocketKey = 'i9lcnrvujqjbvvmv6cyn';

  /// WebSocket App ID - From REVERB_APP_ID
  static const String websocketAppId = '333742';

  /// WebSocket Protocol - wss for HTTPS, ws for HTTP
  static String get _wsScheme => 'wss'; // Always wss for production SSL

  /// Full WebSocket URL with proper path
  /// Format: wss://deliveryavaroa.info:443/app/i9lcnrvujqjbvvmv6cyn
  static String get websocketUrl {
    return 'wss://$websocketHost/app/$websocketKey';
  }

  /// Alternative WebSocket URL without port (for standard 443)
  static String get websocketUrlAlt {
    return '$_wsScheme://$websocketHost/app/$websocketKey';
  }

  // Auth endpoint for private channel authentication
  static const String broadcastingAuth = '/broadcasting/auth';

  // Auth
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String refreshToken = '/auth/refresh';

  // Registration
  static const String registerPersonal = '/auth/register/personal';
  static const String registerVehicle = '/auth/register/vehicle';
  static const String registerDocuments = '/auth/register/documents';
  static const String registerStatus = '/auth/register/status';

  // Forgot Password
  static const String forgotPasswordSendOtp = '/auth/forgot-password/send-otp';
  static const String forgotPasswordVerifyOtp =
      '/auth/forgot-password/verify-otp';
  static const String forgotPasswordReset = '/auth/forgot-password/reset';
  static const String forgotPasswordResendOtp =
      '/auth/forgot-password/resend-otp';

  // Driver Profile
  static const String driverProfile = '/driver/profile';
  static const String driverUpdateProfile = '/driver/profile';
  static const String driverAvailability = '/driver/availability';
  static const String driverStats = '/driver/stats';
  static const String driverOnline = '/driver/online';
  static const String driverOffline = '/driver/offline';

  // Location
  static const String driverUpdateLocation = '/driver/location';
  static const String driverGetLocation = '/driver/location';
  static const String driverStatus = '/driver/status';

  // Documents
  static const String driverDocuments = '/driver/documents';
  static const String driverDocumentsUpload = '/driver/documents';
  static String driverDocumentDelete(String id) => '/driver/documents/$id';

  // Deliveries
  static const String deliveriesAvailable = '/deliveries/available';
  static const String deliveriesActive = '/deliveries/active';
  static const String deliveriesHistory = '/deliveries/history';
  static String deliveryAccept(String trip) => '/deliveries/$trip/accept';
  static String deliveryReject(String trip) => '/deliveries/$trip/reject';
  static String deliveryUpdateStatus(String trip) => '/deliveries/$trip/status';
  static String deliveryComplete(String trip) => '/deliveries/$trip/complete';
  static String deliveryGetPod(String trip) => '/deliveries/$trip/pod';

  // Wallet
  static const String driverWallet = '/driver/wallet';
  static const String driverWalletTransactions = '/driver/wallet/transactions';
  static const String driverWalletTopup = '/driver/wallet/topup-request';

  // Earnings
  static const String driverEarnings = '/driver/earnings';
  static const String driverEarningsDaily = '/driver/earnings/daily';
  static const String driverEarningsTransactions =
      '/driver/earnings/transactions';

  // Dashboard
  static const String driverDashboard = '/driver/dashboard';
}
