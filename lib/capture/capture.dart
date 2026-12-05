import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import 'parser.dart';

const _channel = MethodChannel('money_tracker/capture');

class CaptureStatus {
  const CaptureStatus({
    this.enabled = false,
    this.access = false,
    this.apps = const {},
  });

  final bool enabled;
  final bool access;

  /// Package name -> wallet id.
  final Map<String, int> apps;
}

Future<CaptureStatus> captureStatus() async {
  final map = await _channel.invokeMapMethod<String, Object?>('status');
  return CaptureStatus(
    enabled: map!['enabled'] as bool,
    access: map['access'] as bool,
    apps: Map<String, int>.from(jsonDecode(map['apps'] as String) as Map),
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
  final CaptureStatus status;
  try {
    status = await captureStatus();
    raw = (await _channel.invokeMethod<String>('pending'))!;
  } on MissingPluginException {
    return; // not running on Android (tests)
  }
  final items = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  if (items.isEmpty) return;
  final wallets = {
    for (final w in await db.select(db.wallets).get()) w.id: w.kind,
  };
  await db.transaction(() async {
    for (final item in items) {
      final title = item['title'] as String;
      final text = item['text'] as String;
      final parsed = parseNotification(
        title,
        text,
        wallet: wallets[status.apps[item['app']]] == 'ewallet',
      );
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
