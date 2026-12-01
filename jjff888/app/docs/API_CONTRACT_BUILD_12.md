# Build 12 API Contract — Editorial Content Delivery

API version: `1.2.0`  
OpenAPI source of truth: `OPENAPI_BUILD_12.json`

## Public read-only endpoints

### `GET /api/v1/editorial/delivery/status`

Returns the current publication-feed cursor and the server's negotiated page limit.

```json
{
  "server_cursor": 125,
  "page_limit": 5,
  "supported_content_types": ["quran", "dua", "ziyarat", "library", "audio", "tasbih", "article"]
}
```

The client accepts a page limit from 1 through 5 and requests the smaller of that value and its own hard limit. An empty or malformed supported-content list is treated as a contract error.

### `GET /api/v1/editorial/delivery/changes?after_cursor=120&limit=5`

Returns immutable publication snapshots or withdrawal tombstones after the supplied cursor. `limit` is bounded by the API to 1–5.

```json
{
  "changes": [
    {
      "cursor": 121,
      "content_id": "4c3a4206-3c66-49d7-b20d-e44907e47a21",
      "content_type": "dua",
      "content_key": "morning-supplication",
      "action": "publish",
      "version": 3,
      "payload": {
        "id": "4c3a4206-3c66-49d7-b20d-e44907e47a21",
        "content_type": "dua",
        "content_key": "morning-supplication",
        "title": "Sample title",
        "body": "Illustrative payload only",
        "source_metadata": {
          "source": {
            "source_name": "Publisher / book title",
            "author": "Author",
            "edition": "Edition",
            "locator": "Volume/page/section",
            "rights_status": "permission_granted",
            "rights_reference": "Permission reference",
            "source_url": "https://publisher.example/source"
          }
        },
        "content_metadata": {"categoryKey": "daily"},
        "version": 3,
        "published_at": "2026-11-29T00:00:00Z"
      },
      "sha256": "<64-character-hex-digest>",
      "created_at": "2026-11-29T00:00:00Z"
    }
  ],
  "next_cursor": 121,
  "server_cursor": 125,
  "has_more": true
}
```

The `has_more` field must equal `next_cursor < server_cursor`. The Flutter client rejects inconsistent page metadata and does not commit that page's cursor. If `server_cursor` increases while a multi-page sync is running, the client follows the newest cursor returned by subsequent pages. A run stops after 20 pages and reports `hasMore` when more events remain.

## Event integrity rules

- Event cursors are strictly increasing.
- Event `content_id`, `content_type`, `content_key`, and `version` must match the immutable payload envelope.
- SHA-256 is computed from canonical UTF-8 JSON (`ensure_ascii=False`, keys sorted, compact separators).
- The maximum canonical payload size is 5 MiB. Server approval rejects larger snapshots with HTTP 413; the mobile client independently rejects an oversized event.
- Publish events use `action: publish`; withdrawal events use `action: withdraw` and carry an identity/version tombstone.
- Publication source metadata is nested at `payload.source_metadata.source`; the inner bibliographic keys are snake_case.
- Source and rights declarations are claims requiring independent human and rights-holder verification; a URL and digest do not prove authenticity or ownership.

## Typed local targets

| `content_type` | SQLite destination |
|---|---|
| `quran`, `dua`, `ziyarat`, `tasbih`, `article` | `content_entries` |
| `library` | `library_books`, `library_chapters` |
| `audio` | `audio_tracks` |

Each page and cursor are committed atomically. A withdrawn item is made non-approved in the applicable repository. Existing reader bookmarks remain unless a specific library chapter is physically removed by a replacement book version.

## Audio asset replacement safety

A change to the stream URL or expected SHA-256 removes the previous local download state and playback position in the same SQLite transaction, and enqueues the previous app-owned file path for cleanup. In-flight downloads record their temporary `.part` path and use an expected-source compare-and-set before marking a file downloaded. Cleanup cancels/waits for active download completion and only deletes normalized paths inside the application's audio directory. Failed file deletions remain queued for retry.

## Privacy boundary

These public GET endpoints do not accept bearer tokens and do not upload favorites, reading progress, bookmarks, device location or account data. The content update action is user-initiated. Background/push delivery is not enabled.
