/// Centralized API route definitions matching `artifacts/api-server`.
class ApiEndpoints {
  ApiEndpoints._();

  static const String health = '/api/healthz';
  static const String appVersion = '/api/app-version';

  // Auth
  static const String authMe = '/api/auth/me';
  static const String login = '/api/login';
  static const String logout = '/api/logout';
  static const String mobileLogout = '/api/mobile-auth/logout';
  static const String promoteAdmin = '/api/auth/promote-admin';

  // Users
  static const String users = '/api/users';
  static String user(int id) => '/api/users/$id';

  // Colonies
  static const String colonies = '/api/colonies';
  static const String joinColony = '/api/colonies/join';
  static const String pendingMembers = '/api/colonies/pending-members';
  static const String verifyMember = '/api/colonies/verify-member';
  static String colony(int id) => '/api/colonies/$id';

  // Feed & Stats
  static const String feedStats = '/api/feed/stats';
  static const String feedActivity = '/api/feed/activity';

  // Posts & Comments
  static const String posts = '/api/posts';
  static String post(int id) => '/api/posts/$id';
  static String likePost(int id) => '/api/posts/$id/like';
  static String postComments(int postId) => '/api/posts/$postId/comments';
  static String comment(int id) => '/api/comments/$id';

  // Marketplace
  static const String marketplace = '/api/marketplace';
  static String listing(int id) => '/api/marketplace/$id';

  // Events
  static const String events = '/api/events';
  static String event(int id) => '/api/events/$id';
  static String rsvpEvent(int id) => '/api/events/$id/rsvp';

  // Safety Alerts
  static const String alerts = '/api/alerts';
  static String alert(int id) => '/api/alerts/$id';
  static String resolveAlert(int id) => '/api/alerts/$id/resolve';

  // Shared Resources
  static const String resources = '/api/resources';
  static String resource(int id) => '/api/resources/$id';

  // Hostels & PG
  static const String hostels = '/api/hostels';
  static String hostel(int id) => '/api/hostels/$id';

  // Messages
  static const String conversations = '/api/messages/conversations';
  static const String messages = '/api/messages';
  static String thread(int neighborId) => '/api/messages/$neighborId';
  static String message(int id) => '/api/messages/$id';
  static String clearChat(int neighborId) => '/api/messages/clear/$neighborId';

  // Feedback & AI
  static const String feedback = '/api/feedback';
  static const String aiQuery = '/api/ai/query';
}

