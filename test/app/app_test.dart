import 'dart:convert';

import 'package:fajr_rise/app/controller.dart';
import 'package:fajr_rise/app/strings.dart';
import 'package:fajr_rise/data/app_data.dart';
import 'package:fajr_rise/data/prayer_api.dart';
import 'package:fajr_rise/domain/alarm_plan.dart';
import 'package:fajr_rise/domain/calendar_day.dart';
import 'package:fajr_rise/domain/challenge_method.dart';
import 'package:fajr_rise/domain/qr_challenge.dart';
import 'package:fajr_rise/domain/wake_stats.dart';
import 'package:fajr_rise/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the native side and holds alarms like the OS would.
class FakePhone {
  final Map<String, String> alarms = {};
  List<Map<String, Object>> events = [];
  final Set<String> scanLabels = {};
  String permission = 'authorized';
  String? pending;
  String? objectAnswer = 'match';
  Map<String, Object?> lastTexts = {};

  Future<Object?> handle(MethodCall call) async {
    if (call.method == 'objectMatch') {
      lastTexts = Map.from(call.arguments as Map);
    }
    if (call.method == 'schedule') {
      scanLabels.add((call.arguments as Map)['scanLabel'] as String);
    }
    switch (call.method) {
      case 'engine':
        return 'alarmKit';
      case 'authorization' || 'requestAuthorization':
        return permission;
      case 'list':
        return [
          for (final e in alarms.entries)
            {'id': e.key, 'fingerprint': e.value, 'alerting': false},
        ];
      case 'schedule':
        final a = call.arguments as Map;
        alarms[a['id'] as String] = a['fingerprint'] as String;
      case 'cancel':
        alarms.remove(call.arguments);
      case 'events':
        return events;
      case 'removeEvents':
        events = events.skip(call.arguments as int).toList();
      case 'takePendingChallenge':
        final id = pending;
        pending = null;
        return id;
      case 'objectSetup':
        return 'saved';
      case 'objectMatch':
        return objectAnswer;
      case 'diagnostics':
        return {'notifications': true, 'camera': true};
    }
    return null;
  }
}

/// Fajr at 03:20 UTC on every day of the requested month.
http.Response fakeMonth(http.Request request) {
  final parts = request.url.pathSegments;
  final year = int.parse(parts[2]), month = int.parse(parts[3]);
  String two(int n) => n.toString().padLeft(2, '0');
  return http.Response(
    jsonEncode({
      'data': [
        for (var d = 1; d <= CalendarDay(year, month + 1, 0).day; d++)
          {
            'timings': {
              'Fajr': '$year-${two(month)}-${two(d)}T03:20:00+00:00',
              'Sunrise': '$year-${two(month)}-${two(d)}T04:40:00+00:00',
            },
            'date': {
              'gregorian': {'date': '${two(d)}-${two(month)}-$year'},
            },
            'meta': {
              'latitude': 8.8888888,
              'longitude': 7.7777777,
              'timezone': 'Asia/Beirut',
            },
          },
      ],
    }),
    200,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePhone phone;
  late AppData data;
  late DateTime now;
  var online = true;
  final day = CalendarDay(2026, 12, 23);

  setUp(() {
    phone = FakePhone();
    online = true;
    now = DateTime.utc(2026, 12, 22, 20);
    data = AppData()
      ..onboarded = true
      ..place = const Place.at(33.89, 35.5, 'Beirut')
      ..qr = QrIdentity.generate(placeLabel: 'Bathroom');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('fajrrise/alarm'),
          phone.handle,
        );
  });

  AppController controller() => AppController(
    data: data,
    save: (_) async {},
    clock: () => now,
    api: PrayerApi(
      MockClient(
        (request) async =>
            online ? fakeMonth(request) : throw http.ClientException('offline'),
      ),
    ),
  );

  /// Created outside the simulated clock of widget tests. Otherwise the first
  /// refresh would wait forever for that clock to move.
  Future<AppController> ready(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final c = controller();
        await c.refresh();
        return c;
      }))!;

  test('schedules alarms and stays quiet on a second run', () async {
    final c = controller();
    await c.refresh();
    expect(c.failure, isNull);
    expect(c.report!.nextIsDependable, isTrue);
    expect(phone.alarms, hasLength(30));
    final before = Map.of(phone.alarms);
    await c.refresh();
    expect(phone.alarms, before);
  });

  test('keeps working offline from saved times', () async {
    await controller().refresh();
    online = false;
    phone.alarms.clear();
    final c = controller();
    await c.refresh();
    expect(c.report!.nextIsDependable, isTrue);
    expect(c.prayerProblem, isNull);
  });

  test('a new method while offline never reuses the old times', () async {
    final c = controller();
    await c.refresh();
    online = false;
    await c.change((d) => d.methodId = 3);
    expect(c.nextFajr, isNull);
    expect(c.prayerProblem, PrayerApiProblem.offline);
    expect(phone.alarms, isEmpty);
  });

  test('a city is looked up by name, never by returned coordinates', () async {
    final urls = <Uri>[];
    data.place = const Place.city('Beirut', 'Lebanon');
    final c = AppController(
      data: data,
      save: (_) async {},
      clock: () => now,
      api: PrayerApi(
        MockClient((request) async {
          urls.add(request.url);
          return fakeMonth(request);
        }),
      ),
    );
    await c.refresh();
    expect(urls, hasLength(3));
    for (final url in urls) {
      expect(url.path, startsWith('/v1/calendarByCity/'));
      expect(url.queryParameters['city'], 'Beirut');
      expect(url.queryParameters.keys, isNot(contains('latitude')));
    }
  });

  test('a new QR code replaces every scheduled alarm', () async {
    final c = controller();
    await c.refresh();
    final before = Map.of(phone.alarms);
    await c.change((d) => d.qr = QrIdentity.generate(placeLabel: 'Kitchen'));
    expect(phone.alarms.keys.toSet(), before.keys.toSet());
    for (final id in before.keys) {
      expect(phone.alarms[id], isNot(before[id]));
    }
  });

  test('dismissing is not waking: later alarms stay until the scan', () async {
    final c = controller();
    await c.refresh();
    now = DateTime.utc(2026, 12, 23, 3, 11);
    phone.events = [
      {
        'type': 'dismissed',
        'alarmId': alarmId(day, AlarmKind.main),
        'at': now.millisecondsSinceEpoch,
      },
    ];
    await c.refresh();
    expect(c.challengeDay, day);
    expect(data.records[day]!.outcome, ChallengeOutcome.pending);
    expect(phone.alarms, contains(alarmId(day, AlarmKind.rescue)));

    await c.finishChallenge(day, ChallengeOutcome.qrCompleted);
    expect(phone.alarms, isNot(contains(alarmId(day, AlarmKind.backup))));
    expect(phone.alarms, isNot(contains(alarmId(day, AlarmKind.rescue))));
    expect(data.records[day]!.prayerConfirmedAt, isNull);
    expect(c.stats.averageTimeToScan, const Duration(minutes: 1));
  });

  test('a morning without an answer becomes missed after sunrise', () async {
    final c = controller();
    await c.refresh();
    now = DateTime.utc(2026, 12, 23, 4, 30);
    await c.refresh();
    expect(c.stats.missed, 0);
    now = DateTime.utc(2026, 12, 23, 4, 41);
    await c.refresh();
    expect(c.stats.missed, 1);
    expect(c.challengeDay, isNull);
  });

  test('snooze is scheduled and does not cancel the rescue alarm', () async {
    final c = controller();
    await c.refresh();
    now = DateTime.utc(2026, 12, 23, 3, 11);
    expect(await c.snooze(day), isTrue);
    expect(phone.alarms, contains(alarmId(day, AlarmKind.snooze)));
    expect(c.challengeDay, isNull);
    expect(phone.alarms, contains(alarmId(day, AlarmKind.rescue)));
  });

  test('the challenge returns when the snooze is over', () async {
    final c = controller();
    await c.refresh();
    now = DateTime.utc(2026, 12, 23, 3, 11);
    await c.snooze(day);
    now = now.add(const Duration(minutes: 5));
    await c.refresh();
    expect(c.challengeDay, day);
  });

  test('finishing a test never touches real alarms or statistics', () async {
    final c = controller();
    await c.refresh();
    expect(await c.startTest(), isTrue);
    final real = phone.alarms.length - 1;
    await c.finishChallenge(testDay, ChallengeOutcome.qrCompleted);
    expect(data.testedAt, isNotNull);
    expect(c.stats.total, 0);
    expect(phone.alarms.length, greaterThanOrEqualTo(real));
  });

  test('an object is trusted only after its test worked', () async {
    data.language = 'en';
    final c = controller();
    await c.refresh();
    data.preferObject = true;
    expect(await c.photographObject(), isTrue);
    expect(data.method, ChallengeMethod.qr);

    phone.objectAnswer = null;
    expect(await c.testObject(), isFalse);
    expect(data.method, ChallengeMethod.qr);

    phone.objectAnswer = 'match';
    phone.scanLabels.clear();
    expect(await c.testObject(), isTrue);
    expect(data.method, ChallengeMethod.object);
    // Alarms already set must now offer the camera, not the scanner.
    expect(phone.scanLabels, {'Open camera'});

    // New photos need a new test.
    await c.photographObject();
    expect(data.method, ChallengeMethod.qr);
  });

  test('the QR backup is offered only when a code exists', () async {
    final c = controller();
    await c.refresh();
    await c.findObject();
    expect(phone.lastTexts, contains('backup'));
    data.qr = null;
    await c.findObject();
    expect(phone.lastTexts, isNot(contains('backup')));
  });

  test('data saved before the object challenge still loads', () {
    final old = jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>
      ..remove('preferObject')
      ..remove('object');
    final loaded = AppData.fromJson(old);
    expect(loaded.method, ChallengeMethod.qr);
    expect(loaded.qr!.payload, data.qr!.payload);
  });

  testWidgets('the camera finishes the challenge as an object match', (
    tester,
  ) async {
    data
      ..language = 'en'
      ..preferObject = true
      ..object = const ObjectTarget(label: 'Sink', tested: true);
    phone.pending = alarmId(day, AlarmKind.main);
    final c = await ready(tester);
    await tester.pumpWidget(FajrRiseApp(controller: c));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Get up and find it'), findsOneWidget);
    expect(find.text('Sink'), findsWidgets);
    await tester.runAsync(() async {
      await tester.tap(find.text('Open camera'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    expect(data.records[day]!.outcome, ChallengeOutcome.objectCompleted);
    expect(data.records[day]!.prayerConfirmedAt, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('all data survives saving and loading', () async {
    SharedPreferences.setMockInitialValues({});
    final c = controller();
    await c.refresh();
    data
      ..language = 'en'
      ..usualBedtime = 1400
      ..preferObject = true
      ..object = const ObjectTarget(label: 'Sink', tested: true)
      ..records[day] = WakeRecord(
        day: day,
        outcome: ChallengeOutcome.qrCompleted,
        prayerConfirmedAt: now,
      );
    final store = await AppStore.open();
    await store.save(data);
    expect(store.load().toJson(), data.toJson());
  });

  test('every text exists in both languages', () {
    for (final key in Strings.keys) {
      final pair = Strings.pair(key);
      expect(pair, hasLength(2), reason: key);
      expect(pair.every((t) => t.trim().isNotEmpty), isTrue, reason: key);
      expect(pair[0].contains('{}'), pair[1].contains('{}'), reason: key);
    }
  });

  for (final language in ['en', 'ar']) {
    for (final theme in ['light', 'dark']) {
      testWidgets('screens fit a phone: $language, $theme', (tester) async {
        // The size of an iPhone 14.
        tester.view
          ..physicalSize = const Size(1170, 2532)
          ..devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        data
          ..language = language
          ..theme = theme
          ..preferObject = true
          ..object = const ObjectTarget(label: 'Sink', tested: true);
        final c = await ready(tester);
        await tester.pumpWidget(FajrRiseApp(controller: c));
        await tester.pump();
        final s = Strings(language);
        expect(find.text(s.t('alarmSet')), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.text(s.t('alarmSet')))),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        for (final tab in ['sleep', 'stats', 'settings']) {
          await tester.tap(find.text(s.t(tab)).last);
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
        }
        for (final page in [
          'alarm',
          'prayerTimes',
          'qrChallenge',
          'diagnostics',
        ]) {
          await tester.tap(find.text(s.t(page)).last);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull, reason: page);
          await tester.tap(find.byType(BackButton));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('never shows the alarm as set without permission', (
    tester,
  ) async {
    phone.permission = 'denied';
    data.language = 'en';
    final c = await ready(tester);
    await tester.pumpWidget(FajrRiseApp(controller: c));
    await tester.pump();
    expect(find.text('Alarm is set'), findsNothing);
    expect(find.text('Alarm is NOT set'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
