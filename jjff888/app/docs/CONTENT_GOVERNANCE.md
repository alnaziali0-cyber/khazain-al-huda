# Religious Content Governance

Any Quran, dua, ziyarat, hadith, ruling, or book passage imported into the application must carry source metadata. `SourceReference.isPublishable` checks basic bibliographic/rights metadata completeness; it is not a substitute for human scholarly review or rights verification. Build 04 additionally checks a declared rights pathway and an HTTPS evidence URL. Those fields are supplied by the importer and are not independently verified by the app.

Required metadata fields:
- Source/book title.
- Author or compiler.
- Edition/printing identifier.
- Rights or license statement.
- Rights status (`open_license`, `public_domain`, `permission_granted`, or `first_party`).
- Rights evidence URL using HTTPS; open/first-party declarations also require a license/declaration identifier.

Recommended additional fields:
- Publisher, volume, page, chapter.
- Stable source URL and retrieval date.
- Text edition identifier and normalization notes.
- Reviewer identity, review date and review status (stored locally in Build 05; not an authenticated identity).

Do not publish unattributed text, silently normalize sacred text, or infer a citation from a similar-looking source. Quran text must be checked against the chosen canonical text and script edition. Hadith and devotional text must retain book, edition and location references. Copyrighted books and recordings need permission or an applicable license before download or redistribution.


## Build 04 import lifecycle

1. A JSON bundle is parsed with `schemaVersion: 1` and a `passages` array.
2. Each record must include a unique ID, supported content type, title, text and complete `source` object.
3. The importer validates all records before writing, then inserts source and passage rows in one SQLite transaction.
4. Imported rows are always assigned `pending_review`. The importer cannot publish records.
5. The public library and reader query only rows whose status is `approved`.
6. Build 05 adds a local single-device approve/reject workflow and records reviewer name, decision and notes. It is not account authentication, a trusted signature, role-based authorization, or remote audit.

The importer is a transport/validation mechanism, not a scholarly verification service, rights clearance tool, or endorsement of the submitted source. `example.org` in the schema illustration is a placeholder; replace it with actual evidence and independently inspect it.


## Build 05 local review workflow

- The review screen lists only `pending_review` records and exposes source, author, edition, rights declaration, evidence URL and a passage preview.
- The reviewer must enter a name and a reason of at least eight characters. Each decision is stored transactionally with the content status and a `content_review_events` audit row.
- Quran items must additionally pass the structural metadata validator before an approval can be committed.
- This workflow does not prove the reviewer's identity, verify source URLs, certify copyright status, or compare Quran text with an authoritative edition. Use it only as a local editorial aid until a properly authenticated backend workflow exists.


## Book ingestion — Build 06

Book packages are inserted into `library_books` and `library_chapters` with `review_status = pending_review`. The import contract requires source title, author, edition, rights statement and a declared rights pathway with HTTPS evidence. This is only a metadata completeness gate. A human must verify the exact edition and the actual permission/license text before approving. The review screen exposes all chapter bodies and bibliographic evidence; a local audit event records the reviewer label and note.

The local reviewer label is not identity authentication. Production release requires server-side identity, role-based authorization, durable remote audit logs and an independent rights-verification process.
