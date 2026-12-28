import '../../domain/entities/course.dart';
import '../../domain/entities/lesson.dart';

// Placeholder content for the static UI. Replace with a repository when the
// data layer is built; no screen reads this file directly.

const sampleStudentName = 'Sample Student';

const sampleCourses = [
  Course(
    id: 'physics',
    title: 'Physics Fundamentals',
    description:
        'Build a solid understanding of motion, forces and energy through '
        'short lessons and worked examples.',
    lessons: [
      Lesson(
        id: 'physics-1',
        title: 'Introduction to motion',
        duration: Duration(minutes: 12, seconds: 30),
        sizeMb: 48,
        isCompleted: true,
        downloadStatus: DownloadStatus.downloaded,
      ),
      Lesson(
        id: 'physics-2',
        title: 'Speed and velocity',
        duration: Duration(minutes: 15, seconds: 10),
        sizeMb: 57,
        isCompleted: true,
      ),
      Lesson(
        id: 'physics-3',
        title: "Newton's laws of motion",
        duration: Duration(minutes: 18, seconds: 45),
        sizeMb: 71,
        lastPosition: Duration(minutes: 7, seconds: 20),
        downloadStatus: DownloadStatus.downloaded,
      ),
      Lesson(
        id: 'physics-4',
        title: 'Work, energy and power',
        duration: Duration(minutes: 21),
        sizeMb: 80,
        downloadStatus: DownloadStatus.downloading,
        downloadProgress: 0.45,
      ),
      Lesson(
        id: 'physics-5',
        title: 'Circular motion',
        duration: Duration(minutes: 16, seconds: 5),
        sizeMb: 62,
      ),
    ],
  ),
  Course(
    id: 'math',
    title: 'Higher Mathematics',
    description:
        'Practise algebra, functions and calculus step by step, from the '
        'basics to exam-level problems.',
    lessons: [
      Lesson(
        id: 'math-1',
        title: 'Functions and graphs',
        duration: Duration(minutes: 14, seconds: 20),
        sizeMb: 52,
        isCompleted: true,
      ),
      Lesson(
        id: 'math-2',
        title: 'Limits',
        duration: Duration(minutes: 17, seconds: 40),
        sizeMb: 66,
        lastPosition: Duration(minutes: 3, seconds: 15),
      ),
      Lesson(
        id: 'math-3',
        title: 'Introduction to derivatives',
        duration: Duration(minutes: 22, seconds: 15),
        sizeMb: 84,
      ),
      Lesson(
        id: 'math-4',
        title: 'Integration basics',
        duration: Duration(minutes: 19, seconds: 30),
        sizeMb: 73,
      ),
    ],
  ),
  Course(
    id: 'english',
    title: 'English Grammar and Writing',
    description:
        'Write clearly and correctly with practical lessons on sentence '
        'structure, tenses and essays.',
    lessons: [
      Lesson(
        id: 'english-1',
        title: 'Parts of speech',
        duration: Duration(minutes: 10, seconds: 45),
        sizeMb: 39,
      ),
      Lesson(
        id: 'english-2',
        title: 'Using tenses correctly',
        duration: Duration(minutes: 13, seconds: 25),
        sizeMb: 50,
      ),
      Lesson(
        id: 'english-3',
        title: 'Planning an essay',
        duration: Duration(minutes: 16),
        sizeMb: 61,
      ),
    ],
  ),
];
