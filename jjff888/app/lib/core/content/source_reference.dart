/// Bibliographic and rights metadata required for imported religious content.
///
/// Completeness is not proof of legal clearance. Imported passages are always
/// stored as `pending_review`; a human rights/source review is still required
/// before content can be approved for display.
class SourceReference {
  const SourceReference({
    required this.sourceTitle,
    required this.author,
    required this.edition,
    required this.rightsStatement,
    this.publisher,
    this.volume,
    this.page,
    this.chapter,
    this.url,
    this.accessedAt,
    this.rightsStatus,
    this.licenseId,
    this.rightsEvidenceUrl,
  });

  final String sourceTitle;
  final String author;
  final String edition;
  final String rightsStatement;
  final String? publisher;
  final int? volume;
  final int? page;
  final String? chapter;
  final String? url;
  final DateTime? accessedAt;

  /// One of: open_license, public_domain, permission_granted, first_party.
  /// This is an importer declaration and must not be treated as independently
  /// verified legal advice or proof.
  final String? rightsStatus;
  final String? licenseId;
  final String? rightsEvidenceUrl;

  /// Checks that bibliographic and rights-description fields are present.
  /// It does not verify whether the rights statement is true.
  bool get isPublishable {
    final normalizedRights = rightsStatement.trim().toLowerCase();
    const unknownRights = {
      'غير محدد',
      'غير معروف',
      'unknown',
      'pending',
      'tbd',
    };
    return sourceTitle.trim().isNotEmpty &&
        author.trim().isNotEmpty &&
        edition.trim().isNotEmpty &&
        normalizedRights.isNotEmpty &&
        !unknownRights.contains(normalizedRights);
  }

  /// Checks that a declared rights pathway and evidence URL are supplied.
  /// The evidence itself still requires review before a record is approved.
  bool get hasRightsEvidence {
    final status = rightsStatus?.trim().toLowerCase();
    final evidence = Uri.tryParse(rightsEvidenceUrl?.trim() ?? '');
    final hasHttpsEvidence = evidence != null &&
        evidence.scheme.toLowerCase() == 'https' &&
        evidence.host.isNotEmpty;
    if (!hasHttpsEvidence) return false;

    switch (status) {
      case 'open_license':
        return licenseId?.trim().isNotEmpty == true;
      case 'public_domain':
      case 'permission_granted':
        return true;
      case 'first_party':
        return licenseId?.trim().isNotEmpty == true;
      default:
        return false;
    }
  }

  Map<String, Object?> toJson() => {
        'sourceTitle': sourceTitle,
        'author': author,
        'edition': edition,
        'rightsStatement': rightsStatement,
        'publisher': publisher,
        'volume': volume,
        'page': page,
        'chapter': chapter,
        'url': url,
        'accessedAt': accessedAt?.toUtc().toIso8601String(),
        'rightsStatus': rightsStatus,
        'licenseId': licenseId,
        'rightsEvidenceUrl': rightsEvidenceUrl,
      };

  factory SourceReference.fromJson(Map<String, Object?> json) {
    final rawAccessedAt = json['accessedAt'];
    final rawVolume = json['volume'];
    final rawPage = json['page'];
    return SourceReference(
      sourceTitle: json['sourceTitle'] as String? ?? '',
      author: json['author'] as String? ?? '',
      edition: json['edition'] as String? ?? '',
      rightsStatement: json['rightsStatement'] as String? ?? '',
      publisher: json['publisher'] as String?,
      volume: rawVolume is num ? rawVolume.toInt() : null,
      page: rawPage is num ? rawPage.toInt() : null,
      chapter: json['chapter'] as String?,
      url: json['url'] as String?,
      accessedAt: rawAccessedAt is String
          ? DateTime.tryParse(rawAccessedAt)
          : null,
      rightsStatus: json['rightsStatus'] as String?,
      licenseId: json['licenseId'] as String?,
      rightsEvidenceUrl: json['rightsEvidenceUrl'] as String?,
    );
  }
}

class AttributedPassage {
  const AttributedPassage({
    required this.id,
    required this.contentType,
    required this.text,
    required this.source,
    this.title = '',
    this.metadata = const <String, Object?>{},
  });

  final String id;
  final String contentType;
  final String title;
  final String text;
  final SourceReference source;
  final Map<String, Object?> metadata;

  /// Ready to enter the editorial review queue, not ready for public display.
  bool get isReadyForReview =>
      id.trim().isNotEmpty &&
      contentType.trim().isNotEmpty &&
      text.trim().isNotEmpty &&
      source.isPublishable &&
      source.hasRightsEvidence;
}
