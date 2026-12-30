import 'package:connecting_neighbors/core/services/app_update_service.dart';
import 'package:connecting_neighbors/core/utils/formatters.dart';
import 'package:connecting_neighbors/core/utils/nav_history.dart';
import 'package:connecting_neighbors/core/utils/search_utils.dart';
import 'package:connecting_neighbors/core/utils/validators.dart';
import 'package:connecting_neighbors/features/chat/chat_screen.dart';
import 'package:connecting_neighbors/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Search utils', () {
    test('matches all terms across fields in any order including Hindi', () {
      expect(
        matchesSearch('  PRIYA  bike ', ['Bike for sale', null, 'Priya']),
        isTrue,
      );
      expect(matchesSearch('bike helmet', ['bike', 'Priya']), isFalse);
      expect(matchesSearch('', [null]), isTrue);
      expect(matchesSearch('घर', ['मेरा घर']), isTrue);
    });
  });

  group('Version comparison', () {
    test('only strictly newer strict semver triggers update prompt', () {
      expect(isNewerVersion('1.10.0', '1.9.9'), isTrue);
      expect(isNewerVersion('2.0.0', '1.12.1'), isTrue);
      expect(isNewerVersion('1.0.1', '1.1.0'), isFalse);
      expect(isNewerVersion('1.1.0', '1.1.0'), isFalse);
      for (final bad in [null, '1.3', '', '1.3.0-beta', 'abc']) {
        expect(isNewerVersion(bad, '1.1.0'), isFalse);
      }
    });
  });

  group('Validators', () {
    test('price validation allows paise and rejects invalid inputs', () {
      final empty = Validators.parsePrice(' ');
      expect(empty.isValid, isTrue);
      expect(empty.value, isNull);

      final valid = Validators.parsePrice(' 250.50 ');
      expect(valid.isValid, isTrue);
      expect(valid.value, 250.5);

      for (final bad in ['0', '1.234', '-2', '3abc', '2e4', 'Infinity']) {
        expect(Validators.parsePrice(bad).isValid, isFalse);
      }
    });

    test('local event date preserves minutes and rejects calendar rollovers', () {
      final leap = Validators.parseLocalEventDate('2028-02-29 18:05');
      expect(leap?.hour, 18);
      expect(leap?.minute, 5);
      for (final bad in [
        '2027-02-29 10:00',
        '2028-01-01 24:00',
        '2028-03-32 00:00',
        'invalid',
      ]) {
        expect(Validators.parseLocalEventDate(bad), isNull);
      }
    });
  });

  group('Formatters', () {
    test('formats Indian Rupees accurately', () {
      expect(formatInr(null), 'Free');
      expect(formatInr(125000), '₹1,25,000');
      expect(formatInr(250.5), '₹250.50');
    });

    test('computes initials and greetings safely', () {
      expect(initialsOf('Priya Sharma'), 'PS');
      expect(initialsOf('Sandeep'), 'S');
      expect(initialsOf(''), 'N');
      expect(timeBasedGreeting(now: DateTime(2026, 1, 1, 9)), 'Good morning');
      expect(timeBasedGreeting(now: DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(timeBasedGreeting(now: DateTime(2026, 1, 1, 20)), 'Good evening');
    });
  });

  group('Models JSON parsing', () {
    test('parses marketplace listing with string or numeric price', () {
      final listing = MarketplaceListing.fromJson({
        'id': 7,
        'sellerId': 3,
        'seller': {
          'id': 3,
          'replitId': 'abc',
          'name': 'Priya',
          'username': 'priya',
          'isVerified': true,
          'joinedAt': '2026-01-10T10:00:00Z',
        },
        'title': 'Study Table',
        'description': 'Solid wood',
        'price': '3500.50',
        'type': 'sell',
        'category': 'furniture',
        'isAvailable': true,
        'createdAt': '2026-01-11T10:00:00Z',
      });
      expect(listing.id, 7);
      expect(listing.price, 3500.5);
      expect(listing.seller.isVerified, isTrue);
    });
  });

  group('BackNavigationStack', () {
    test('steps back one screen at a time to home then exits', () {
      final stack = BackNavigationStack();
      stack.recordVisit('/feed');
      stack.recordVisit('/marketplace');
      stack.recordVisit('/more');
      stack.recordVisit('/chat');

      expect(stack.popTarget('/chat'), '/more');
      expect(stack.popTarget('/more'), '/marketplace');
      expect(stack.popTarget('/marketplace'), '/feed');
      expect(stack.popTarget('/feed'), '/');
      expect(stack.popTarget('/'), isNull);
    });

    test('falls back to /more for deep-linked secondary routes and resets on home', () {
      final deep = BackNavigationStack(['/alerts']);
      expect(deep.popTarget('/alerts'), '/more');
      expect(deep.popTarget('/more'), '/');
      expect(deep.popTarget('/'), isNull);

      final bounced = BackNavigationStack();
      bounced.recordVisit('/feed');
      bounced.recordVisit('/events');
      bounced.recordVisit('/feed');
      expect(bounced.history, ['/', '/feed']);

      bounced.recordVisit('/more');
      bounced.recordVisit('/');
      expect(bounced.history, ['/']);
    });
  });

  group('App update helpers', () {
    test('shouldOfferUpdate respects semver and Android versionCode', () {
      AppVersionInfo info(String v, int? code) => AppVersionInfo(
            latestVersion: v,
            minSupportedVersion: '1.0.0',
            apkUrl: 'https://example.com/app.apk',
            releaseNotes: 'notes',
            androidVersionCode: code,
          );

      expect(
        shouldOfferUpdate(
          info: info('2.1.0', 210),
          installedVersion: '2.0.0',
          installedBuildNumber: 200,
        ),
        isTrue,
      );
      expect(
        shouldOfferUpdate(
          info: info('2.1.0', 211),
          installedVersion: '2.1.0',
          installedBuildNumber: 210,
        ),
        isTrue,
      );
      expect(
        shouldOfferUpdate(
          info: info('2.1.0', 210),
          installedVersion: '2.1.0',
          installedBuildNumber: 210,
        ),
        isFalse,
      );
      expect(
        shouldOfferUpdate(
          info: info('2.0.0', 220),
          installedVersion: '2.1.0',
          installedBuildNumber: 210,
        ),
        isFalse,
      );
    });

    test('formatBytes formats zero, KB, and MB cleanly', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512 * 1024), '512 KB');
      expect(formatBytes(58 * 1024 * 1024), '58.0 MB');
    });
  });

  group('Chat day labels', () {
    test('returns Today, Yesterday, and formatted date for older messages', () {
      final now = DateTime(2026, 12, 30, 18, 0);
      expect(formatChatDayLabel(DateTime(2026, 12, 30, 9, 15), now: now), 'Today');
      expect(formatChatDayLabel(DateTime(2026, 12, 29, 23, 59), now: now), 'Yesterday');
      expect(formatChatDayLabel(DateTime(2026, 12, 20, 12, 0), now: now), '20 Dec 2026');
    });
  });
}

