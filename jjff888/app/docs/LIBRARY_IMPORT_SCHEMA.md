# Library Import Schema — Build 06

A single JSON envelope can contain several books. Schema version is `1`.

```json
{
  "schemaVersion": 1,
  "books": [
    {
      "id": "book-unique-id",
      "title": "Book title",
      "category": "Ethics",
      "description": "Optional short description",
      "language": "ar",
      "source": {
        "sourceTitle": "Exact source or edition title",
        "author": "Author or compiler",
        "edition": "Edition / printing details",
        "rightsStatement": "Specific statement of the reuse basis",
        "rightsStatus": "open_license",
        "licenseId": "CC-BY-4.0",
        "rightsEvidenceUrl": "https://publisher.example/rights",
        "publisher": "Publisher",
        "url": "https://publisher.example/book"
      },
      "chapters": [
        {
          "id": "book-unique-id-chapter-1",
          "number": 1,
          "title": "Chapter one",
          "text": "Full chapter body",
          "pageStart": 1,
          "pageEnd": 12
        }
      ]
    }
  ]
}
```

## Constraints

- Maximum raw payload: 5 MiB UTF-8.
- Maximum books per payload: 100.
- Maximum chapters per book: 500.
- Maximum chapters per payload: 5,000.
- Book IDs and chapter IDs must be unique within a payload and in the database.
- Every book has at least one chapter.
- Chapter numbering begins at 1 and is sequential without gaps.
- Each chapter body is non-empty and no longer than 200,000 characters.
- Optional page numbers must be positive; when both are supplied, `pageEnd >= pageStart`.
- `sourceTitle`, `author`, `edition` and `rightsStatement` must be supplied.
- A declared rights pathway and HTTPS evidence URL are required by the importer.

## Editorial and legal boundary

Passing validation only qualifies a package for local review. It does not authenticate the source, confirm textual fidelity, establish ownership, or independently prove the license. Before approval, compare the complete text with the exact edition, validate all bibliographic data, and verify the applicable license/permission from the rights holder. Never treat placeholder/example URLs or sample data as clearance.

## Public visibility

Books enter `pending_review`. Book records and all of their chapters are returned by public repository methods only when the parent book status is `approved`. A rejection hides the whole book and its chapters. The local reviewer identity is a typed label only; production administration requires authenticated accounts, authorization, and server-side audit controls.
