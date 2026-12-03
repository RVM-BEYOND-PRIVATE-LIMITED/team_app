import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/domain/ess_models.dart';

/// Issue #139: the short-lived URL is not the cache key. The person and the
/// stored photo's stamp are, so a refreshed link does not redownload the same
/// photo and a changed photo does.
void main() {
  test('an org card carries the photo and its cache key', () {
    final first = OrgCard.fromJson({
      'id': 'e0000000-0000-4000-8000-000000000011',
      'full_name': 'Test CAD Faculty',
      'employee_code': 'RVM-011',
      'designation': 'CAD Faculty',
      'photo_url': 'https://storage.test/photo.jpg?token=one',
      'photo_updated_at': '2026-11-21T10:00:00.000Z',
    });
    final refreshed = OrgCard.fromJson({
      'id': 'e0000000-0000-4000-8000-000000000011',
      'full_name': 'Test CAD Faculty',
      'employee_code': 'RVM-011',
      'designation': 'CAD Faculty',
      'photo_url': 'https://storage.test/photo.jpg?token=two',
      'photo_updated_at': '2026-11-21T10:00:00.000Z',
    });

    expect(first.photoUrl, contains('token=one'));
    expect(first.photoUpdatedAt, '2026-11-21T10:00:00.000Z');
    expect(first.photoCacheKey, refreshed.photoCacheKey);

    final changed = OrgCard.fromJson({
      'id': first.id,
      'full_name': first.fullName,
      'photo_url': 'https://storage.test/photo.jpg?token=three',
      'photo_updated_at': '2026-11-21T11:00:00.000Z',
    });
    expect(changed.photoCacheKey, isNot(first.photoCacheKey));
  });

  test('a Wall person carries the same photo fields', () {
    final person = WallPerson.fromJson({
      'id': 'e0000000-0000-4000-8000-000000000011',
      'full_name': 'Test CAD Faculty',
      'employee_code': 'RVM-011',
      'photo_url': 'https://storage.test/photo.jpg?token=one',
      'photo_updated_at': '2026-11-21T10:00:00.000Z',
    });
    expect(person.photoUrl, contains('token=one'));
    expect(person.photoCacheKey, contains('2026-11-21T10:00:00.000Z'));
  });
}
