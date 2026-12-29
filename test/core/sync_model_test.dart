import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/sync/models/sync_model.dart';

void main() {
  test('parses sync response with typed change records', () {
    final sync = SyncModel.fromJson({
      'success': true,
      'data': {
        'changes': [
          {
            'entity': 'COURSE',
            'id': 'course-1',
            'op': 'UPSERT',
            'record': {
              'id': 'course-1',
              'title': 'Dart',
              'category': 'PROGRAMMING',
              'level': 'BEGINNER',
              'status': 'IN_PROGRESS',
              'instructorName': 'IMRAN_INSTRUCTOR',
              'lessonCount': 3,
              'isEnrolled': true,
              'rev': 2,
              'createdAt': '2026-01-01T00:00:00Z',
              'updatedAt': '2026-01-02T00:00:00Z',
            },
          },
        ],
        'cursor': 'cursor-1',
        'hasMore': false,
      },
    });

    expect(sync.success, isTrue);
    expect(sync.data.cursor, 'cursor-1');
    expect(sync.data.hasMore, isFalse);
    final change = sync.data.changes.single;
    expect(change.entity, Entity.course);
    expect(change.op, Op.upsert);
    expect(change.record.category, Category.programming);
    expect(change.record.level, Level.beginner);
    expect(change.record.status, Status.inProgress);
    expect(change.record.instructorName, InstructorName.imranInstructor);
    expect(change.record.isEnrolled, isTrue);
    expect(change.record.createdAt, DateTime.utc(2026));
  });

  test('parses lesson, progress and note record fields', () {
    final record = Record.fromJson({
      'id': 'lesson-1',
      'rev': 1,
      'updatedAt': '2026-02-03T00:00:00Z',
      'courseId': 'course-1',
      'type': 'VIDEO',
      'durationSeconds': 120,
      'positionSeconds': 45,
      'clientUpdatedAt': '2026-02-02T00:00:00Z',
      'body': 'A note',
      'atSeconds': 20,
    });

    expect(record.type, LessonType.video);
    expect(record.durationSeconds, 120);
    expect(record.positionSeconds, 45);
    expect(record.clientUpdatedAt, DateTime.utc(2026, 2, 2));
    expect(record.body, 'A note');
    expect(record.atSeconds, 20);
    expect(record.title, isNull);
  });

  test('rejects an unknown entity value', () {
    expect(
      () => Change.fromJson({
        'entity': 'UNKNOWN',
        'id': 'id',
        'op': 'UPSERT',
        'record': {'id': 'id', 'rev': 1, 'updatedAt': '2026-01-01T00:00:00Z'},
      }),
      throwsFormatException,
    );
  });
}
