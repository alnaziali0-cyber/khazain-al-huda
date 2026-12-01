import 'dart:convert';

import '../../../core/content/library_book_payload.dart';
import '../../../core/content/source_reference.dart';
import '../../../core/database/khazaen_database.dart';

class LibraryImportService {
  LibraryImportService(this._database);

  static const maxPayloadBytes = 5 * 1024 * 1024;
  static const maxBooks = 100;
  static const maxChaptersPerBook = 500;
  static const maxChapterTextLength = 200000;

  final KhazaenDatabase _database;

  Future<int> importJsonForReview(String rawJson) async {
    final books = parsePayload(rawJson);
    return _database.importLibraryBooksForReview(books);
  }

  List<LibraryBookPayload> parsePayload(String rawJson) {
    if (rawJson.trim().isEmpty) {
      throw const LibraryImportException('ألصق حزمة JSON أولاً.');
    }
    if (utf8.encode(rawJson).length > maxPayloadBytes) {
      throw const LibraryImportException('حجم الحزمة يتجاوز 5 ميغابايت.');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (error) {
      throw LibraryImportException('ملف JSON غير صالح: ${error.message}');
    }
    if (decoded is! Map) {
      throw const LibraryImportException('يجب أن يكون جذر الملف كائناً.');
    }
    final root = Map<String, Object?>.from(decoded);
    if (root['schemaVersion'] != 1) {
      throw const LibraryImportException('إصدار المخطط غير مدعوم؛ الإصدار المطلوب 1.');
    }
    final rawBooks = root['books'];
    if (rawBooks is! List || rawBooks.isEmpty) {
      throw const LibraryImportException('الحقل books يجب أن يحتوي كتاباً واحداً على الأقل.');
    }
    if (rawBooks.length > maxBooks) {
      throw const LibraryImportException('الحد الأعلى للحزمة هو 100 كتاب.');
    }

    final bookIds = <String>{};
    final chapterIds = <String>{};
    final result = <LibraryBookPayload>[];
    var totalChapters = 0;

    for (var bookIndex = 0; bookIndex < rawBooks.length; bookIndex++) {
      final rawBook = rawBooks[bookIndex];
      if (rawBook is! Map) {
        throw LibraryImportException('سجل الكتاب رقم ${bookIndex + 1} ليس كائناً صالحاً.');
      }
      final bookMap = Map<String, Object?>.from(rawBook);
      final rawSource = bookMap['source'];
      if (rawSource is! Map) {
        throw LibraryImportException('بيانات مصدر الكتاب رقم ${bookIndex + 1} مفقودة.');
      }
      final rawChapters = bookMap['chapters'];
      if (rawChapters is! List || rawChapters.isEmpty) {
        throw LibraryImportException('الكتاب رقم ${bookIndex + 1} يجب أن يحتوي فصلاً واحداً على الأقل.');
      }
      if (rawChapters.length > maxChaptersPerBook) {
        throw LibraryImportException('الكتاب رقم ${bookIndex + 1} يتجاوز 500 فصل.');
      }

      try {
        final id = _requiredString(bookMap, 'id');
        final title = _requiredString(bookMap, 'title');
        final category = _requiredString(bookMap, 'category');
        final description = _optionalString(bookMap, 'description');
        final language = _optionalString(bookMap, 'language', fallback: 'ar');
        final source = SourceReference.fromJson(Map<String, Object?>.from(rawSource));
        if (id.length > 160 || title.length > 300 || category.length > 80 || description.length > 2000) {
          throw LibraryImportException('بيانات الكتاب رقم ${bookIndex + 1} تتجاوز الحدود المسموحة.');
        }
        if (!source.isPublishable || !source.hasRightsEvidence) {
          throw LibraryImportException(
            'بيانات المصدر أو دليل الحقوق غير مكتملة للكتاب «$title». يلزم مصدر وحقوق معلنة ودليل HTTPS للمراجعة.',
          );
        }
        if (!bookIds.add(id)) {
          throw LibraryImportException('معرّف كتاب مكرر داخل الحزمة: $id');
        }

        final chapters = <LibraryChapterPayload>[];
        final chapterNumbers = <int>{};
        for (var chapterIndex = 0; chapterIndex < rawChapters.length; chapterIndex++) {
          final rawChapter = rawChapters[chapterIndex];
          if (rawChapter is! Map) {
            throw LibraryImportException('الفصل ${chapterIndex + 1} في «$title» ليس كائناً صالحاً.');
          }
          final chapterMap = Map<String, Object?>.from(rawChapter);
          final chapterId = _requiredString(chapterMap, 'id');
          final chapterTitle = _requiredString(chapterMap, 'title');
          final text = _requiredString(chapterMap, 'text');
          final numberValue = chapterMap['number'];
          if (numberValue is! int || numberValue < 1) {
            throw LibraryImportException('رقم الفصل غير صالح في «$title».');
          }
          final pageStart = _optionalPositiveInt(chapterMap, 'pageStart');
          final pageEnd = _optionalPositiveInt(chapterMap, 'pageEnd');
          if (pageStart != null && pageEnd != null && pageEnd < pageStart) {
            throw LibraryImportException('نطاق الصفحات غير صحيح في فصل «$chapterTitle».');
          }
          if (chapterId.length > 180 || chapterTitle.length > 300 || text.length > maxChapterTextLength) {
            throw LibraryImportException('بيانات الفصل «$chapterTitle» تتجاوز الحدود المسموحة.');
          }
          if (!chapterIds.add(chapterId)) {
            throw LibraryImportException('معرّف فصل مكرر داخل الحزمة: $chapterId');
          }
          if (!chapterNumbers.add(numberValue)) {
            throw LibraryImportException('رقم فصل مكرر في الكتاب «$title»: $numberValue');
          }
          chapters.add(LibraryChapterPayload(
            id: chapterId,
            number: numberValue,
            title: chapterTitle,
            text: text,
            pageStart: pageStart,
            pageEnd: pageEnd,
          ));
        }
        chapters.sort((a, b) => a.number.compareTo(b.number));
        if (chapters.first.number != 1) {
          throw LibraryImportException('يجب أن يبدأ ترقيم فصول «$title» من الرقم 1.');
        }
        for (var index = 0; index < chapters.length; index++) {
          if (chapters[index].number != index + 1) {
            throw LibraryImportException('ترقيم فصول «$title» يجب أن يكون متسلسلاً دون فجوات.');
          }
        }
        result.add(LibraryBookPayload(
          id: id,
          title: title,
          category: category,
          description: description,
          language: language,
          source: source,
          chapters: List.unmodifiable(chapters),
        ));
        totalChapters += chapters.length;
      } on LibraryImportException {
        rethrow;
      } on TypeError catch (error) {
        throw LibraryImportException('أنواع الحقول غير صحيحة في الكتاب رقم ${bookIndex + 1}: $error');
      } on FormatException catch (error) {
        throw LibraryImportException('بيانات المصدر غير صحيحة في الكتاب رقم ${bookIndex + 1}: ${error.message}');
      }
    }
    if (totalChapters > 5000) {
      throw const LibraryImportException('الحد الأعلى للحزمة هو 5000 فصل إجمالاً.');
    }
    return List.unmodifiable(result);
  }

  String _requiredString(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw LibraryImportException('الحقل $key مطلوب ويجب ألا يكون فارغاً.');
    }
    return value.trim();
  }

  String _optionalString(Map<String, Object?> map, String key, {String fallback = ''}) {
    final value = map[key];
    if (value == null) return fallback;
    if (value is! String) throw LibraryImportException('الحقل $key يجب أن يكون نصاً.');
    return value.trim();
  }

  int? _optionalPositiveInt(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null) return null;
    if (value is! int || value < 1) {
      throw LibraryImportException('الحقل $key يجب أن يكون عدداً صحيحاً موجباً.');
    }
    return value;
  }
}

