# Quran Content Bundle — Schema v1

This document defines the shape of a **single-surah record** accepted by the existing JSON import envelope. It does not provide Quran text and does not identify a preferred text authority. Only import a text edition after its provenance, script style, license/permission, and transcription have been checked against the publisher's authoritative source.

## Envelope

- The outer import envelope remains `schemaVersion: 1` with a `passages` array.
- Each surah is one passage with `contentType: "quran"`.
- `text` contains the exact complete surah text for basic catalogue text search. Do not reconstruct it by modifying orthography or removing diacritics.
- `metadata.surahNumber` is an integer from 1 to 114.
- `metadata.ayahs` is a non-empty array, limited to 286 items. Each item has a sequential `numberInSurah` beginning at 1 and non-empty `text`.
- `numberInQuran` is optional but, when present, must increase strictly across the surah.
- `revelationType` may be `meccan` or `medinan`; it is display metadata, not a verification signal. If supplied, it must use one of these values.
- `hasBasmala` is optional boolean metadata. The application does not inject basmala text itself.

## Template (not importable as-is)

Replace every placeholder with content verified against the selected text edition. The values below are placeholders, not Quran text:

```json
{
  "schemaVersion": 1,
  "passages": [
    {
      "id": "quran-surah-001-edition-id",
      "contentType": "quran",
      "title": "اسم السورة حسب الطبعة",
      "text": "[استبدل هذا الحقل بالنص الكامل المطابق للمصدر]",
      "metadata": {
        "surahNumber": 1,
        "revelationType": "meccan",
        "hasBasmala": true,
        "ayahs": [
          {
            "numberInSurah": 1,
            "numberInQuran": 1,
            "text": "[النص الأصلي للآية كما في المصدر]"
          }
        ]
      },
      "source": {
        "sourceTitle": "اسم مصدر النص",
        "author": "المؤلف أو الجهة المسؤولة",
        "edition": "معرّف الطبعة والرسم والضبط",
        "rightsStatement": "بيان دقيق لحقوق إعادة الاستخدام",
        "rightsStatus": "open_license",
        "licenseId": "معرّف الترخيص",
        "rightsEvidenceUrl": "https://example.org/replace-with-real-evidence",
        "publisher": "الناشر",
        "url": "https://example.org/replace-with-source"
      }
    }
  ]
}
```

## Workflow

1. Import stores every record as `pending_review`; it never publishes automatically.
2. The local review UI checks the Quran metadata structure before allowing an approval action.
3. A reviewer must independently compare the full text, ayah segmentation, numbering, script/orthography, bibliographic information, and rights evidence with the authoritative edition.
4. The local review name and note are stored in an audit table. This is not user authentication, a trusted digital signature, or a remote editorial approval service.
5. The public Quran catalogue and reader load only records with `review_status = approved` and valid metadata structure.
6. The catalogue expects one record per surah number. If multiple approved records claim the same surah number, every conflicting record is hidden until the conflict is corrected. Deep links use the same duplicate check and cannot bypass it.
7. The catalogue reports the number of available surahs out of 114 and identifies missing surah numbers; this measures dataset completeness, not textual authenticity.

Structural validation does **not** prove textual correctness. The application must not present a record as verified merely because it passed JSON parsing or local review.
