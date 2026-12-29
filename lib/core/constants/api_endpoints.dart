abstract final class ApiEndpoints {
  static const baseUrl = 'https://jobs-task-api.bornocode.com/api/v1';

  static const login = '/auth/login';
  static const refresh = '/auth/refresh';
  static const logout = '/auth/logout';
  static const me = '/me';
  static const courses = '/courses';
  static String courseLessons(String courseId) => '/courses/$courseId/lessons';
  static String lessonPlayback(String lessonId) =>
      '/lessons/$lessonId/playback';
  static String lessonProgress(String lessonId) =>
      '/lessons/$lessonId/progress';
  static const syncPull = '/sync/pull?limit=200';
  static const syncPush = '/sync/push';
}
