import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../models/courses_model.dart';
import '../models/lessons_model.dart';

/// [isComplete] is false when some pages could not be read, so a course
/// missing from [courses] may still exist on the server.
typedef CourseList = ({List<Datum> courses, bool isComplete});

abstract interface class CoursesRemoteDataSource {
  /// Fetches every page of courses, enrolled or not.
  Future<CourseList> getCourses();

  Future<List<LessonModel>> getLessons(String courseId);
}

class ApiCoursesRemoteDataSource implements CoursesRemoteDataSource {
  const ApiCoursesRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<CourseList> getCourses() async {
    final courses = <Datum>[];
    for (var page = 1; ; page++) {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.courses,
        queryParameters: {'page': page},
      );
      final body = response.data;
      if (body == null) {
        throw const FormatException('Empty courses response');
      }
      final result = CoursesModel.fromJson(body);
      // A server that ignores the page would send the same one forever.
      if (result.meta.page != page) {
        return (courses: courses, isComplete: false);
      }
      courses.addAll(result.data);
      if (!result.meta.hasNext) return (courses: courses, isComplete: true);
    }
  }

  @override
  Future<List<LessonModel>> getLessons(String courseId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.courseLessons(courseId),
    );
    final body = response.data;
    if (body == null) {
      throw const FormatException('Empty lessons response');
    }
    return LessonsModel.fromJson(body).data;
  }
}

final coursesRemoteDataSourceProvider = Provider<CoursesRemoteDataSource>(
  (ref) => ApiCoursesRemoteDataSource(ref.watch(dioProvider)),
);
