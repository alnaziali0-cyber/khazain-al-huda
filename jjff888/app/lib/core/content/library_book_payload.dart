import 'source_reference.dart';

/// One chapter received from an attributed library import package.
class LibraryChapterPayload {
  const LibraryChapterPayload({
    required this.id,
    required this.number,
    required this.title,
    required this.text,
    this.pageStart,
    this.pageEnd,
  });

  final String id;
  final int number;
  final String title;
  final String text;
  final int? pageStart;
  final int? pageEnd;
}

/// A book and its chapter content; all imported items enter editorial review.
class LibraryBookPayload {
  const LibraryBookPayload({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.language,
    required this.source,
    required this.chapters,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final String language;
  final SourceReference source;
  final List<LibraryChapterPayload> chapters;
}

/// Validation failure while reading a local library import package.
class LibraryImportException implements Exception {
  const LibraryImportException(this.message);
  final String message;

  @override
  String toString() => message;
}
