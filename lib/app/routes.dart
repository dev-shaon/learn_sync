abstract final class AppRoutes {
  static const login = '/login';
  static const home = '/home';
  static const courses = '/courses';
  static const downloads = '/downloads';
  static const profile = '/profile';

  static String course(String courseId) => '$courses/$courseId';

  static String lesson(String courseId, String lessonId) =>
      '${course(courseId)}/lessons/$lessonId';
}
