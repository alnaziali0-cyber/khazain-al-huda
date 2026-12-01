# Audio Engine — Build 09

## Delivered application flows

- Approved-only audio catalogue with title/artist/source search and category filters.
- Single app-wide `KhazaenAudioHandler` using `just_audio` and `audio_service`.
- Queue, initial/current track selection, previous/next, seek, repeat, and app-managed queue reordering for shuffle (so Windows/Linux do not depend on a backend shuffle-order implementation).
- Periodic progress persistence and queue/current-track restoration after restart.
- Audio JSON manifest importer. All imported records enter `pending_review`.
- Review queue with full source and rights evidence display and approve/reject audit events.
- Native/desktop file download manager with a shared cancellable controller, live progress, redirect checks, file-size cap, MIME check, optional SHA-256 verification and atomic temporary-file rename.
- Web playback supported by `just_audio`; local downloads are disabled on web in this build.
- Audio bookmarks are surfaced in the general Favorites screen.

## Database changes

SQLite schema v6 adds:

- `audio_tracks`
- `audio_review_events`
- `audio_downloads`
- `audio_playback_progress`
- `audio_queue_items.is_current` for restoration of the selected queue item

The v4-to-v6 upgrade creates the v5 audio tables and then adds the current queue marker. A v5 database receives only the v6 column migration. Existing tables and content are not dropped.

## Manifest schema

Root object:

- `schemaVersion`: integer `1`
- `tracks`: 1–500 track objects

Track fields:

- `id`, `title`, `category`, `streamUrl`, `source`: required
- `artist`, `collection`, `durationMs`, `artworkUrl`, `mimeType`, `sha256`: optional
- `category`: `quran`, `dua`, `ziyarat`, or `other`
- `streamUrl` and optional `artworkUrl`: HTTPS URLs without embedded credentials
- `durationMs`: 1–86,400,000 when supplied
- `sha256`: optional 64-character hexadecimal digest
- `source`: bibliographic and rights fields as used by `SourceReference`

The import parser performs structural validation only. It does not independently authenticate a publisher, confirm ownership, or prove legal permission. Human review must check the publisher's actual grant and whether that grant covers streaming, caching/download, offline use, and redistribution in this app.

## Download controls

- Only approved tracks can be downloaded.
- HTTPS is required for the initial and final media URL.
- Redirects are limited to four.
- Maximum downloaded file size: 500 MiB.
- Accepted MIME types: `audio/*`, `application/octet-stream`, and `video/mp4` for audio-bearing MP4 containers.
- File content is hashed with SHA-256; it is compared against the manifest digest when supplied.
- A `.part` temporary file is renamed into the app support directory after verification.
- The file is not advertised as downloaded until checksum and local-path metadata are committed.
- Web uses a clear unsupported-download state; browser caching is not represented as a permanent offline download.

A publisher-supplied checksum is highly recommended. A checksum verifies file integrity, not copyright permission or the correctness of the recording.

## Platform status

- Android/iOS/macOS: `just_audio` native playback. `audio_service` background integration is configured in the Dart layer; native runner manifest/background capability setup remains documented in `platform/AUDIO_BACKGROUND_PLAYBACK.md`.
- Web: `just_audio` browser playback and `audio_service` Web media integration. Cross-origin providers must permit the app origin through CORS. Local file download is not enabled.
- Windows/Linux: `just_audio_media_kit` provides the media_kit playback backend. Linux additionally uses `audio_service_mpris` for desktop media controls where an MPRIS-capable desktop environment exists. MPRIS 0.2.1 does not expose external shuffle/loop-state controls, even though shuffle/repeat remain available inside the app. Windows uses in-app controls; `audio_service` does not provide its Android/iOS system notification integration there.

## Not yet release-certified

- No real audio catalogue or copyrighted recording is bundled.
- No publisher API has been connected.
- Native Android/iOS background playback must be tested after generating platform runner folders and applying the documented platform setup.
- Web CORS, browser autoplay restrictions, Linux MPRIS desktops, Windows codecs, audio focus, interruptions, headset buttons and lock-screen metadata require real-device/desktop QA.
- Reviewer name/note are local audit labels, not authenticated identities or enforced roles. Production review must move to an authenticated backend if multiple people can import/approve content.
