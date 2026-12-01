import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/core/sync/sync_api_client.dart';

void main() {
  group('Sync API client configuration', () {
    test('accepts HTTPS public endpoints', () {
      expect(SyncApiClient(baseUrl: 'https://api.example.org').isConfigured, isTrue);
    });

    test('allows HTTP only for local development hosts', () {
      expect(SyncApiClient(baseUrl: 'http://localhost:8000').isConfigured, isTrue);
      expect(SyncApiClient(baseUrl: 'http://10.0.2.2:8000').isConfigured, isTrue);
      expect(SyncApiClient(baseUrl: 'http://api.example.org').isConfigured, isFalse);
    });

    test('rejects credential-bearing or malformed API URLs', () {
      expect(
        SyncApiClient(baseUrl: 'https://user:password@api.example.org').isConfigured,
        isFalse,
      );
      expect(SyncApiClient(baseUrl: 'not a URL').isConfigured, isFalse);
      expect(SyncApiClient(baseUrl: '').isConfigured, isFalse);
    });
  });

  group('Authentication response validation', () {
    test('parses a complete token response', () {
      final session = AuthSession.fromJson({
        'user_id': 'user-123',
        'email': 'person@example.org',
        'access_token': 'access-token',
        'refresh_token': 'refresh-token',
        'expires_in': 900,
      });
      expect(session.userId, 'user-123');
      expect(session.expiresIn, 900);
    });

    test('preserves role and email-verification claims from the API', () {
      final session = AuthSession.fromJson({
        'user_id': 'admin-123',
        'email': 'admin@example.org',
        'access_token': 'access-token',
        'refresh_token': 'refresh-token',
        'expires_in': 900,
        'role': 'admin',
        'email_verified': true,
      });
      expect(session.role, 'admin');
      expect(session.emailVerified, isTrue);
    });

    test('uses safe defaults for legacy or unknown role fields', () {
      final session = AuthSession.fromJson({
        'user_id': 'user-123',
        'email': 'person@example.org',
        'access_token': 'access-token',
        'refresh_token': 'refresh-token',
        'expires_in': 900,
        'role': 'root',
        'email_verified': 'yes',
      });
      expect(session.role, 'user');
      expect(session.emailVerified, isFalse);
    });

    test('rejects incomplete token responses with a safe API error', () {
      expect(
        () => AuthSession.fromJson({'user_id': 'user-123'}),
        throwsA(isA<SyncApiException>()),
      );
    });
  });
}
