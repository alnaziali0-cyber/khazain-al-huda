import 'dart:convert';

import '../../../core/content/source_reference.dart';
import '../../../core/database/khazaen_database.dart';

class ContentImportService {
  ContentImportService(this._database);

  static const maxPayloadBytes = 5 * 1024 * 1024;
  final KhazaenDatabase _database;

  Future<int> importJsonForReview(String rawJson) async {
    final passages = parsePayload(rawJson);
    return _database.importPassagesForReview(passages);
  }

  List<AttributedPassage> parsePayload(String rawJson) {
    if (rawJson.trim().isEmpty) {
      throw const ContentImportException('ألصق ملف JSON أولاً.');
    }
    if (utf8.encode(rawJson).length > maxPayloadBytes) {
      throw const ContentImportException('حجم الملف يتجاوز الحد المسموح وهو 5 ميغابايت.');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (error) {
      throw ContentImportException('ملف JSON غير صالح: ${error.message}');
    }

    if (decoded is! Map) {
      throw const ContentImportException('يجب أن يكون جذر JSON كائناً يحتوي schemaVersion وpassages.');
    }
    final root = Map<String, Object?>.from(decoded);
    if (root['schemaVersion'] != 1) {
      throw const ContentImportException('إصدار مخطط الملف غير مدعوم. الإصدار المطلوب هو 1.');
    }
    final rawPassages = root['passages'];
    if (rawPassages is! List || rawPassages.isEmpty) {
      throw const ContentImportException('الحقل passages يجب أن يحتوي سجلاً واحداً على الأقل.');
    }
    if (rawPassages.length > 5000) {
      throw const ContentImportException('الحزمة تتجاوز الحد الأقصى وهو 5000 سجل.');
    }

    final result = <AttributedPassage>[];
    for (var index = 0; index < rawPassages.length; index++) {
      final rawPassage = rawPassages[index];
      if (rawPassage is! Map) {
        throw ContentImportException('السجل رقم ${index + 1} ليس كائناً صالحاً.');
      }
      final passageMap = Map<String, Object?>.from(rawPassage);
      final rawSource = passageMap['source'];
      if (rawSource is! Map) {
        throw ContentImportException('بيانات المصدر مفقودة في السجل رقم ${index + 1}.');
      }

      final sourceMap = Map<String, Object?>.from(rawSource);
      final metadataValue = passageMap['metadata'];
      if (metadataValue != null && metadataValue is! Map) {
        throw ContentImportException('metadata يجب أن يكون كائناً في السجل رقم ${index + 1}.');
      }

      try {
        final passage = AttributedPassage(
          id: _requiredString(passageMap, 'id'),
          contentType: _requiredString(passageMap, 'contentType'),
          title: _requiredString(passageMap, 'title'),
          text: _requiredString(passageMap, 'text'),
          source: SourceReference.fromJson(sourceMap),
          metadata: metadataValue == null
              ? const <String, Object?>{}
              : Map<String, Object?>.from(metadataValue as Map),
        );
        if (!passage.isReadyForReview) {
          throw ContentImportException(
            'السجل رقم ${index + 1} لا يملك بيانات مصدر وحقوق استخدام ودليل HTTPS مكتملة.',
          );
        }
        result.add(passage);
      } on ContentImportException {
        rethrow;
      } on TypeError catch (error) {
        throw ContentImportException('أنواع الحقول غير صحيحة في السجل رقم ${index + 1}: $error');
      } on FormatException catch (error) {
        throw ContentImportException('صيغة المصدر غير صحيحة في السجل رقم ${index + 1}: ${error.message}');
      }
    }
    return result;
  }

  String _requiredString(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw ContentImportException('الحقل $key مطلوب ويجب أن يكون نصاً غير فارغ.');
    }
    return value.trim();
  }
}
