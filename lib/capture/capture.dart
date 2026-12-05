import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import 'parser.dart';

const _channel = MethodChannel('money_tracker/capture');

/// Bumped by pull to refresh, so Pengaturan re-reads the status.
final captureRefresh = ValueNotifier(0);

class CaptureStatus {
  const CaptureStatus({
    this.enabled = false,
    this.access = false,
    this.apps = const {},
    this.last,
  });

  final bool enabled;
  final bool access;

  /// Selected package names. The value is unused; 1.0.0 stored a wallet id there.
  final Map<String, int> apps;

  /// The latest notification received from a selected app.
  final ({String title, String text, DateTime time})? last;
}

Future<CaptureStatus> captureStatus() async {
  final map = await _channel.invokeMapMethod<String, Object?>('status');
  final last = map!['last'] as String?;
  final item = last == null ? null : jsonDecode(last) as Map<String, dynamic>;
  return CaptureStatus(
    enabled: map['enabled'] as bool,
    access: map['access'] as bool,
    apps: Map<String, int>.from(jsonDecode(map['apps'] as String) as Map),
    last: item == null
        ? null
        : (
            title: item['title'] as String,
            text: item['text'] as String,
            time: DateTime.fromMillisecondsSinceEpoch(item['time'] as int),
          ),
  );
}

Future<void> setCaptureEnabled(bool value) =>
    _channel.invokeMethod('setEnabled', value);

Future<void> setCaptureApps(Map<String, int> apps) =>
    _channel.invokeMethod('setApps', apps);

Future<void> openAccessSettings() =>
    _channel.invokeMethod('openAccessSettings');

Future<List<({String package, String label})>> installedApps() async => [
  for (final m in (await _channel.invokeListMethod<Map<Object?, Object?>>(
    'installedApps',
  ))!)
    (package: m['package'] as String, label: m['label'] as String),
];

/// Turns queued notifications into drafts, then removes them from the queue.
Future<void> importNotifications(AppDatabase db) async {
  final String raw;
  try {
    raw = (await _channel.invokeMethod<String>('pending'))!;
  } on MissingPluginException {
    return; // not running on Android (tests)
  }
  final items = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  if (items.isEmpty) return;
  await db.transaction(() async {
    for (final item in items) {
      final title = item['title'] as String;
      final text = item['text'] as String;
      final parsed = parseNotification(title, text);
      if (parsed == null) continue;
      await db
          .into(db.notificationDrafts)
          .insert(
            NotificationDraftsCompanion.insert(
              sourceApp: item['app'] as String,
              dedupKey: item['id'] as String,
              type: Value(parsed.type),
              amount: parsed.amount,
              postedAt: (item['time'] as int) ~/ 1000,
              rawText: Value('$title\n$text'),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  });
  await _channel.invokeMethod('acknowledge', [
    for (final item in items) item['id'],
  ]);
}

/// Marks a draft handled and forgets its text.
Future<void> closeDraft(AppDatabase db, int id, String status) =>
    (db.update(db.notificationDrafts)..where((d) => d.id.equals(id))).write(
      NotificationDraftsCompanion(
        status: Value(status),
        rawText: const Value(null),
      ),
    );
