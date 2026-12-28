abstract final class ApiEndpoints {
  /// Full base URL without a trailing slash. While this is empty, the API
  /// client throws instead of sending requests.
  static const baseUrl = 'https://jobs-task-api.bornocode.com/api/v1';

  static const login = '/auth/login';
  static const refresh = '/auth/refresh';


  // Add paths below, each starting with a slash:
  // static const example = '/example';
  // static String exampleById(String id) => '/example/$id';
}
