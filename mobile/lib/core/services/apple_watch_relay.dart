import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:calcetto_mvp/core/services/cloud.dart';

/// Riceve i comandi dal companion watchOS. Il token del dispositivo resta nel
/// Keychain dell'iPhone e ogni comando viene confermato soltanto dal server.
class AppleWatchRelay {
  AppleWatchRelay._();
  static final instance = AppleWatchRelay._();
  static const _channel = MethodChannel('hayko/apple_watch');

  void initialize() {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'sync') throw MissingPluginException();
      final request = Map<String, dynamic>.from(call.arguments as Map);
      return synchronize(request);
    });
  }

  Future<String> _deviceToken(String userId) async {
    final saved = await _channel.invokeMethod<String>('getToken', userId);
    if (saved != null && saved.isNotEmpty) return saved;
    final code = await Cloud.client.rpc('hayko_watch_pairing_code') as String;
    final redeemed = Map<String, dynamic>.from(
        await Cloud.client.rpc('hayko_watch_redeem', params: {
      'p_code': code,
      'p_label': 'Apple Watch',
    }) as Map);
    final token = redeemed['token'] as String;
    await _channel.invokeMethod<void>('setToken', {
      'userId': userId,
      'token': token,
    });
    return token;
  }

  Future<Map<String, dynamic>> synchronize(Map<String, dynamic> request) async {
    final userId = Cloud.ready ? Cloud.client.auth.currentUser?.id : null;
    if (userId == null) return {'status': 'unpaired', 'ackIds': <String>[]};
    final ackIds = <String>[];
    final discardedIds = <String>[];
    final errors = <Map<String, String>>[];
    try {
      await Cloud.store.flush();
      if (Cloud.store.pending > 0) {
        return {'status': 'syncing', 'ackIds': ackIds};
      }
      final token = await _deviceToken(userId);
      final params = Map<String, dynamic>.from(request['params'] as Map? ?? {});
      final commands = params['commands'] as List? ?? const [];
      final excludedIds = commands.isEmpty
          ? <String>{}
          : excludedAppleWatchMatchIds(await _footballRows());
      for (final raw in commands) {
        final command = Map<String, dynamic>.from(raw as Map);
        final id = command['id'] as String?;
        if (id == null) continue;
        if (excludedIds.contains(command['matchId'])) {
          discardedIds.add(id);
          continue;
        }
        try {
          await Cloud.client.rpc('hayko_watch_command', params: {
            'p_token': token,
            'p_command': command,
          }).timeout(const Duration(seconds: 12));
          ackIds.add(id);
        } catch (error) {
          errors.add({'id': id, 'message': error.toString()});
          break; // Avvio, gol e chiusura devono restare in ordine.
        }
      }
      final snapshot = await _footballSnapshot(userId);
      unawaited(_channel
          .invokeMethod<void>('publishSnapshot', snapshot)
          .catchError(
              (Object error) => debugPrint('HAYKO_WATCH_CONTEXT: $error')));
      return {
        'status': 'ready',
        'snapshot': snapshot,
        'ackIds': ackIds,
        'discardedIds': discardedIds,
        'errors': errors,
      };
    } catch (error) {
      debugPrint('HAYKO_WATCH_SYNC_ERROR: $error');
      return {
        'status': 'unavailable',
        'ackIds': ackIds,
        'discardedIds': discardedIds,
        'errors': [
          ...errors,
          {'id': '', 'message': error.toString()},
        ],
      };
    }
  }

  Future<Map<String, dynamic>> _footballSnapshot(String userId) async {
    final rows = await _footballRows();
    return selectAppleWatchMatch(rows, userId, DateTime.now());
  }

  Future<List> _footballRows() async =>
      await Cloud.client.rpc('bc_list').timeout(const Duration(seconds: 12))
          as List;
}

/// Comandi creati per sport o leghe che l'orologio non gestisce. Il telefono
/// li scarta esplicitamente senza presentarli come confermati dal server.
Set<String> excludedAppleWatchMatchIds(List rows) {
  final ids = <String>{};
  for (final rawRow in rows) {
    final state = Map<String, dynamic>.from((rawRow as Map)['state'] as Map);
    if ((state['sport'] ?? 'football') == 'football' &&
        (state['type'] ?? 'amateur') == 'amateur') {
      continue;
    }
    for (final rawMatch in state['matches'] as List? ?? const []) {
      final id = (rawMatch as Map)['id'];
      if (id is String) ids.add(id);
    }
  }
  return ids;
}

/// Solo calcio amatoriale: priorità alla partita in corso, poi alla programmata più vicina.
Map<String, dynamic> selectAppleWatchMatch(
    List rows, String userId, DateTime now) {
  Map<String, dynamic>? selected;
  var closest = 1 << 60;
  var bestPriority = 2;
  for (final rawRow in rows) {
    final row = Map<String, dynamic>.from(rawRow as Map);
    final state = Map<String, dynamic>.from(row['state'] as Map);
    if ((state['sport'] ?? 'football') != 'football' ||
        (state['type'] ?? 'amateur') != 'amateur') {
      continue;
    }
    for (final rawMatch in state['matches'] as List? ?? const []) {
      final match = Map<String, dynamic>.from(rawMatch as Map);
      final status = match['status'];
      if (match['creatorId'] != userId ||
          (status != 'live' && status != 'scheduled')) {
        continue;
      }
      final scheduledAt =
          DateTime.tryParse(match['scheduledAt']?.toString() ?? '');
      final priority = status == 'live' ? 0 : 1;
      final distance = scheduledAt?.difference(now).inSeconds.abs() ?? 1 << 30;
      if (priority > bestPriority ||
          (priority == bestPriority && distance >= closest)) {
        continue;
      }
      bestPriority = priority;
      closest = distance;
      selected = {
        'leagueId': state['id'],
        'revision': row['revision'],
        'players': state['players'],
        'match': match,
        'serverTime': now.toUtc().toIso8601String(),
      };
    }
  }
  return selected ?? {'match': null};
}
