import 'package:calcetto_mvp/core/services/apple_watch_relay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Apple Watch sceglie solo calcio amatoriale, live prima delle programmate', () {
    final now = DateTime.utc(2026, 12, 10, 20);
    Map<String, dynamic> league(String id, String sport, List matches,
            {String type = 'amateur'}) => {
          'revision': 7,
          'state': {
            'id': id,
            'sport': sport,
            'type': type,
            'players': [],
            'matches': matches,
          },
        };
    Map<String, dynamic> match(String id, String status, DateTime time,
            {String creator = 'me'}) =>
        {
          'id': id,
          'status': status,
          'creatorId': creator,
          'scheduledAt': time.toIso8601String(),
        };

    final rows = [
      league('padel', 'padel', [match('padel-near', 'scheduled', now)]),
      league('competition', 'football', [match('cup-live', 'live', now)],
          type: 'competition'),
      league('football-a', 'football', [
        match('other-user', 'live', now, creator: 'other'),
        match('football-far', 'scheduled', now.add(const Duration(days: 2))),
      ]),
      league('football-b', 'football', [
        match('football-near', 'scheduled', now.add(const Duration(hours: 1))),
      ]),
    ];
    expect(
        selectAppleWatchMatch(rows, 'me', now)['match']['id'], 'football-near');
    expect(excludedAppleWatchMatchIds(rows), {'padel-near', 'cup-live'});

    (rows[2]['state']['matches'] as List).add(
        match('football-live', 'live', now.subtract(const Duration(days: 1))));
    expect(
        selectAppleWatchMatch(rows, 'me', now)['match']['id'], 'football-live');
    expect(selectAppleWatchMatch(rows, 'nobody', now)['match'], isNull);
    expect(selectAppleWatchMatch([rows[1]], 'me', now)['match'], isNull);
  });
}
