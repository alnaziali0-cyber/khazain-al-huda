# Dua & Ziyarat Content Schema — Build 07

Imported devotional passages continue to use the `content_entries` and `source_references` tables. They remain `pending_review` until a human review decision. `categoryKey` and related catalogue metadata are mandatory at approval time; legacy or unclassified records are not returned by the public devotional catalogue.

## Common record

```json
{
  "id": "unique-stable-id",
  "contentType": "dua",
  "title": "Exact title from the cited edition",
  "text": "Exact reviewed passage text",
  "metadata": {
    "categoryKey": "morning_evening",
    "sequenceNumber": 1
  },
  "source": {
    "sourceTitle": "Exact source title",
    "author": "Author / compiler",
    "edition": "Edition and print details",
    "rightsStatement": "Specific rights statement",
    "rightsStatus": "open_license",
    "licenseId": "Exact license identifier",
    "rightsEvidenceUrl": "https://publisher.example/rights",
    "publisher": "Publisher",
    "volume": 1,
    "page": 12,
    "chapter": "Chapter / section",
    "url": "https://publisher.example/source"
  }
}
```

The values above are structural examples only. Do not import them as a real religious source. The app does not independently verify that a rights declaration or source URL is truthful.

## Dua category keys

- `daily`
- `morning_evening`
- `prayer_taqibat`
- `munajat`
- `occasions` (requires `occasionKey` and Arabic `occasionLabel`)
- `general`

## Ziyarat category keys

- `ahl_albayt`
- `weekdays` (requires `weekdayIndex`)
- `occasions` (requires `occasionKey` and Arabic `occasionLabel`)
- `shrines`
- `general`

Weekday indexing is explicit and locale-independent: `1=Saturday`, `2=Sunday`, `3=Monday`, `4=Tuesday`, `5=Wednesday`, `6=Thursday`, `7=Friday`. The weekday field is only valid with `contentType=ziyarat` and `categoryKey=weekdays`.

`occasionKey` must be a lowercase ASCII identifier containing letters, digits, `_` or `-`, starting with a letter or digit, max 80 characters. `occasionLabel` is the reader-facing label (2–120 characters). `sequenceNumber` is optional and must be an integer from 1 to 100000.

## Editorial gate

The approval flow validates structure and classification only. A reviewer must still compare the exact text against the cited source and edition, inspect volume/page/section where relevant, and independently verify the rights pathway. Local reviewer names and audit events are not authentication or a legally enforceable review process.
