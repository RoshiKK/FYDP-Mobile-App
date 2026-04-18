// constants/api_endpoints.dart

class ApiEndpoints {
  // Base URL — change this to your actual backend URL
  // static const String baseUrl = 'http://localhost:5000';
  // static const String baseUrl = 'http://192.168.10.7:5000';
  //   static const String baseUrl = 'http://172.16.0.70:5000';
static const String baseUrl = 'http://192.168.10.10:5000';

  // static const String baseUrl = 'http://172.16.0.14:5000';


  // ─── Auth ──────────────────────────────────────────────
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String logout = '/auth/logout';
  static const String me = '/auth/me';
  static const String verifyToken = '/auth/verify';
  static const String updateDetails = '/auth/updatedetails';
  static const String updatePassword = '/auth/updatepassword';
  static const String dashboards = '/auth/dashboards';

  // ─── Incidents ─────────────────────────────────────────
  static const String incidents = '/incidents';
  static const String createIncident = '/incidents';
  static String incidentById(String id) => '/incidents/$id';
  static String updateIncident(String id) => '/incidents/$id';
  static String deleteIncident(String id) => '/incidents/$id';
  static String incidentsByUser(String userId) => '/incidents/user/$userId';

  // ─── Departments ───────────────────────────────────────
  static const String departments = '/departments';
  static String departmentById(String id) => '/departments/$id';

  // ─── Drivers ───────────────────────────────────────────
  static const String drivers = '/drivers';
  static String driverById(String id) => '/drivers/$id';
  static String driverAssignments(String id) => '/drivers/$id/assignments';

  // ─── Hospitals ─────────────────────────────────────────
  static const String hospitals = '/hospitals';
  static String hospitalById(String id) => '/hospitals/$id';

  // ─── Admin ─────────────────────────────────────────────
  static const String adminUsers = '/admin/users';
  static String adminUserById(String id) => '/admin/users/$id';
  static const String adminStats = '/admin/stats';

  // ─── Notifications ─────────────────────────────────────
  static const String notifications = '/notifications';
  static String markNotificationRead(String id) => '/notifications/$id/read';
  static const String markAllNotificationsRead = '/notifications/read-all';

  // ─── Uploads ───────────────────────────────────────────
  static const String uploadImage = '/upload/image';
}