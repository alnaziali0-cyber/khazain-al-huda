import '../audio/audio_track_payload.dart';
import 'library_book_payload.dart';
import 'source_reference.dart';

/// Fully validated, typed publication event received from the authenticated
/// product API's public approved-content feed. The server approval does not
/// replace the app's checksum, structure, provenance and local transaction checks.
class RemoteEditorialChange {
  const RemoteEditorialChange({
    required this.cursor,
    required this.remoteId,
    required this.contentType,
    required this.contentKey,
    required this.action,
    required this.version,
    required this.contentHash,
    this.passage,
    this.book,
    this.audioTrack,
    this.ignoredReason,
  });

  final int cursor;
  final String remoteId;
  final String contentType;
  final String contentKey;
  final String action;
  final int version;
  final String contentHash;
  final AttributedPassage? passage;
  final LibraryBookPayload? book;
  final AudioTrackPayload? audioTrack;
  final String? ignoredReason;

  bool get isPublish => action == 'publish';
  bool get isWithdraw => action == 'withdraw';
  bool get isIgnore => action == 'ignore';
}
