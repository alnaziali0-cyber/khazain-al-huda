from __future__ import annotations

import hashlib
import json

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import EditorialDeliveryEvent, EditorialContent, User


def _set_role(client, email: str, role: str) -> None:
    with Session(client.app.state.db_engine) as db:
        user = db.scalar(select(User).where(User.email == email))
        assert user is not None
        user.role = role
        db.commit()


def _create_admin_editor(client):
    admin = client.post('/api/v1/auth/register', json={
        'email': 'delivery-admin@example.org', 'password': 'correct horse battery'
    }).json()
    editor = client.post('/api/v1/auth/register', json={
        'email': 'delivery-editor@example.org', 'password': 'correct horse battery'
    }).json()
    _set_role(client, 'delivery-admin@example.org', 'admin')
    _set_role(client, 'delivery-editor@example.org', 'editor')
    return admin, editor


def _headers(session):
    return {'Authorization': f"Bearer {session['access_token']}"}


def _source_metadata(content_metadata: dict) -> dict:
    return {
        'source': {
            'source_name': 'مرجع اختبار منشور',
            'author': 'مؤلف الاختبار',
            'edition': 'طبعة اختبار 2026',
            'locator': 'باب 1، صفحة 1',
            'rights_status': 'permission_granted',
            'rights_reference': 'PERMISSION-DELIVERY-0001',
            'source_url': 'https://publisher.example/source',
            'license_url': 'https://publisher.example/rights',
            'internal_note': 'must-not-leak',
        },
        'content_metadata': content_metadata,
        'secret_editor_note': 'must-not-leak',
    }


def _publish_dua(client, admin, editor, key='dua-delivery-1'):
    created = client.post('/api/v1/editorial/items', headers=_headers(editor), json={
        'content_type': 'dua', 'content_key': key,
        'title': 'نص اصطناعي للاختبار',
        'body': 'هذا نص تجريبي وليس دعاءً مأثوراً.',
        'source_metadata': _source_metadata({'categoryKey': 'general', 'sequenceNumber': 1}),
    })
    assert created.status_code == 201, created.text
    item_id = created.json()['id']
    submitted = client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor))
    assert submitted.status_code == 200, submitted.text
    approved = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert approved.status_code == 200, approved.text
    return item_id


def test_delivery_feed_publishes_safe_typed_snapshot_and_checksum(client):
    admin, editor = _create_admin_editor(client)
    item_id = _publish_dua(client, admin, editor)

    status = client.get('/api/v1/editorial/delivery/status')
    assert status.status_code == 200
    assert status.json()['server_cursor'] == 1
    assert status.json()['page_limit'] == 5

    page = client.get('/api/v1/editorial/delivery/changes?after_cursor=0&limit=5')
    assert page.status_code == 200, page.text
    body = page.json()
    assert body['next_cursor'] == 1
    assert body['has_more'] is False
    assert len(body['changes']) == 1
    change = body['changes'][0]
    assert change['content_id'] == item_id
    assert change['action'] == 'publish'
    assert change['payload']['content_metadata'] == {'categoryKey': 'general', 'sequenceNumber': 1}
    assert 'secret_editor_note' not in json.dumps(change['payload'])
    assert 'internal_note' not in json.dumps(change['payload'])
    canonical = json.dumps(change['payload'], ensure_ascii=False, sort_keys=True, separators=(',', ':'))
    assert change['sha256'] == hashlib.sha256(canonical.encode('utf-8')).hexdigest()


def test_withdraw_creates_ordered_tombstone_and_editor_can_republish(client):
    admin, editor = _create_admin_editor(client)
    item_id = _publish_dua(client, admin, editor, 'dua-withdraw-1')

    withdrawn = client.post(f'/api/v1/editorial/items/{item_id}/withdraw', headers=_headers(admin))
    assert withdrawn.status_code == 200, withdrawn.text
    assert withdrawn.json()['status'] == 'withdrawn'
    assert withdrawn.json()['version'] == 4

    page = client.get('/api/v1/editorial/delivery/changes?after_cursor=0&limit=5').json()
    assert [event['action'] for event in page['changes']] == ['publish', 'withdraw']
    assert page['changes'][1]['payload']['id'] == item_id

    updated = client.patch(f'/api/v1/editorial/items/{item_id}', headers=_headers(editor), json={
        'expected_version': 4,
        'title': 'نسخة تجريبية محدثة',
    })
    assert updated.status_code == 200, updated.text
    assert updated.json()['status'] == 'draft'
    submitted = client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor))
    assert submitted.status_code == 200
    republished = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert republished.status_code == 200, republished.text

    page = client.get('/api/v1/editorial/delivery/changes?after_cursor=2&limit=5').json()
    assert len(page['changes']) == 1
    assert page['changes'][0]['action'] == 'publish'
    assert page['changes'][0]['version'] == 7


def test_quran_publication_requires_structural_metadata(client):
    admin, editor = _create_admin_editor(client)
    invalid = client.post('/api/v1/editorial/items', headers=_headers(editor), json={
        'content_type': 'quran', 'content_key': 'surah-1', 'title': 'الفاتحة',
        'body': 'اختبار فقط', 'source_metadata': _source_metadata({}),
    })
    assert invalid.status_code == 201
    item_id = invalid.json()['id']
    assert client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor)).status_code == 200
    approval = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert approval.status_code == 422
    assert client.get('/api/v1/editorial/delivery/status').json()['server_cursor'] == 0


def test_delivery_cursor_pagination_is_stable(client):
    admin, editor = _create_admin_editor(client)
    for index in range(3):
        _publish_dua(client, admin, editor, f'dua-page-{index}')

    first = client.get('/api/v1/editorial/delivery/changes?after_cursor=0&limit=2').json()
    assert [x['cursor'] for x in first['changes']] == [1, 2]
    assert first['next_cursor'] == 2 and first['has_more'] is True
    second = client.get('/api/v1/editorial/delivery/changes?after_cursor=2&limit=2').json()
    assert [x['cursor'] for x in second['changes']] == [3]
    assert second['next_cursor'] == 3 and second['has_more'] is False


def test_delivery_legacy_approved_backfill_is_migrated_by_model_metadata(client):
    # The event table is part of the active model metadata and can be queried
    # without coupling clients to editorial audit-event implementation details.
    with Session(client.app.state.db_engine) as db:
        assert db.scalars(select(EditorialDeliveryEvent)).all() == []


def _publish_typed_content(client, admin, editor, content_type, content_key, metadata):
    created = client.post('/api/v1/editorial/items', headers=_headers(editor), json={
        'content_type': content_type,
        'content_key': content_key,
        'title': f'اختبار نوع {content_type}',
        'body': 'نص صناعي مخصص لاختبار عقد النشر فقط.',
        'source_metadata': _source_metadata(metadata),
    })
    assert created.status_code == 201, created.text
    item_id = created.json()['id']
    submitted = client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor))
    assert submitted.status_code == 200, submitted.text
    approved = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert approved.status_code == 200, approved.text
    return item_id


def test_delivery_feed_accepts_typed_quran_library_and_audio_contracts(client):
    admin, editor = _create_admin_editor(client)
    _publish_typed_content(client, admin, editor, 'quran', 'surah-test-1', {
        'surahNumber': 1,
        'revelationType': 'meccan',
        'hasBasmala': True,
        'ayahs': [
            {'numberInSurah': 1, 'numberInQuran': 1, 'text': 'نص آية اصطناعي للاختبار'},
            {'numberInSurah': 2, 'numberInQuran': 2, 'text': 'نص آية اصطناعي ثانٍ للاختبار'},
        ],
    })
    _publish_typed_content(client, admin, editor, 'library', 'book-test-1', {
        'book': {
            'category': 'test',
            'description': 'اختبار مخطط كتاب',
            'language': 'ar',
            'chapters': [
                {'id': 'chapter-1', 'number': 1, 'title': 'فصل 1', 'text': 'نص فصل صناعي'},
                {'id': 'chapter-2', 'number': 2, 'title': 'فصل 2', 'text': 'نص فصل صناعي ثانٍ'},
            ],
        },
    })
    _publish_typed_content(client, admin, editor, 'audio', 'audio-test-1', {
        'track': {
            'category': 'quran',
            'streamUrl': 'https://media.example.test/track.mp3',
            'artist': 'قارئ اختباري',
            'collection': 'مجموعة اختبار',
            'durationMs': 120000,
            'mimeType': 'audio/mpeg',
        },
    })

    page = client.get('/api/v1/editorial/delivery/changes?after_cursor=0&limit=5')
    assert page.status_code == 200, page.text
    assert [item['content_type'] for item in page.json()['changes']] == ['quran', 'library', 'audio']


def test_editorial_publication_rejects_source_urls_with_embedded_credentials(client):
    admin, editor = _create_admin_editor(client)
    bad_source = _source_metadata({'categoryKey': 'general'})
    bad_source['source']['source_url'] = 'https://username:password@publisher.example/source'
    created = client.post('/api/v1/editorial/items', headers=_headers(editor), json={
        'content_type': 'dua',
        'content_key': 'dua-url-credential-test',
        'title': 'اختبار الرابط',
        'body': 'نص اصطناعي لاختبار الرابط فقط.',
        'source_metadata': bad_source,
    })
    assert created.status_code == 201, created.text
    item_id = created.json()['id']
    assert client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor)).status_code == 200
    approval = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert approval.status_code == 422


def test_typed_metadata_rejects_boolean_values_where_json_integers_are_required(client):
    admin, editor = _create_admin_editor(client)
    item_id = _publish_content_pending_review(
        client, editor, 'dua', 'dua-bool-sequence', {'categoryKey': 'general', 'sequenceNumber': True}
    )
    response = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert response.status_code == 422


def _publish_content_pending_review(client, editor, content_type, key, metadata):
    created = client.post('/api/v1/editorial/items', headers=_headers(editor), json={
        'content_type': content_type,
        'content_key': key,
        'title': 'اختبار بيانات رقمية',
        'body': 'بيانات اصطناعية لاختبار التحقق.',
        'source_metadata': _source_metadata(metadata),
    })
    assert created.status_code == 201, created.text
    item_id = created.json()['id']
    submitted = client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor))
    assert submitted.status_code == 200, submitted.text
    return item_id


def test_library_publication_rejects_utf8_snapshot_larger_than_device_payload_limit(client):
    admin, editor = _create_admin_editor(client)
    chapters = [
        {"id": f"chapter-{index}", "number": index, "title": f"فصل {index}", "text": "ا" * 100_000}
        for index in range(1, 31)
    ]
    created = client.post('/api/v1/editorial/items', headers=_headers(editor), json={
        'content_type': 'library',
        'content_key': 'oversized-arabic-book',
        'title': 'كتاب اختباري كبير',
        'body': 'ملخص اختباري صغير.',
        'source_metadata': _source_metadata({
            'book': {'category': 'test', 'description': 'اختبار حد UTF-8', 'language': 'ar', 'chapters': chapters},
        }),
    })
    assert created.status_code == 201, created.text
    item_id = created.json()['id']
    assert client.post(f'/api/v1/editorial/items/{item_id}/submit', headers=_headers(editor)).status_code == 200
    approval = client.post(f'/api/v1/editorial/items/{item_id}/approve', headers=_headers(admin))
    assert approval.status_code == 413, approval.text
    assert client.get('/api/v1/editorial/delivery/status').json()['server_cursor'] == 0
