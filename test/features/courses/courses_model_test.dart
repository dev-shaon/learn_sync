import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/sync/models/sync_model.dart'
    show Category, Level, Status;
import 'package:learn_sync/features/courses/data/models/courses_model.dart';

Map<String, dynamic> _course({
  String id = 'c1',
  bool isEnrolled = true,
  String category = 'PROGRAMMING',
  num? ratingAverage,
}) => {
  'id': id,
  'title': 'Course',
  'description': 'Description',
  'category': category,
  'level': 'BEGINNER',
  'status': 'PUBLISHED',
  'thumbnailUrl': null,
  'instructorId': 'i1',
  'instructorName': 'Any Name',
  'lessonCount': 3,
  'studentCount': 10,
  'isEnrolled': isEnrolled,
  'isBookmarked': false,
  'price': 0,
  'ratingAverage': ratingAverage,
  'ratingCount': 0,
  'rev': 1,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-02T00:00:00.000Z',
};

CoursesModel _parse(List<Map<String, dynamic>> courses) =>
    CoursesModel.fromJson({
      'success': true,
      'data': courses,
      'meta': {
        'page': 1,
        'limit': 20,
        'total': courses.length,
        'totalPages': 1,
        'hasNext': false,
        'hasPrev': false,
      },
    });

void main() {
  test('parses courses and page details', () {
    final model = _parse([_course(ratingAverage: 4.5)]);
    final course = model.data.single;
    expect(course.category, Category.programming);
    expect(course.level, Level.beginner);
    expect(course.status, Status.published);
    expect(course.thumbnailUrl, isNull);
    expect(course.ratingAverage, 4.5);
    expect(model.meta.hasNext, isFalse);
  });

  test('enrolled keeps only enrolled courses', () {
    final model = _parse([_course(), _course(id: 'c2', isEnrolled: false)]);
    expect(model.enrolled.map((c) => c.id), ['c1']);
  });

  test('an unknown category does not stop the course from loading', () {
    expect(_parse([_course(category: 'MUSIC')]).data.single.category, isNull);
  });
}
