import 'dart:convert';

import 'package:fajr_rise/data/prayer_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object> _day(String date, String fajr, String sunrise) => {
  'timings': {'Fajr': fajr, 'Sunrise': sunrise},
  'date': {
    'gregorian': {'date': date},
  },
  'meta': {'latitude': 33.89, 'longitude': 35.5, 'timezone': 'Asia/Beirut'},
};

String _body(List<Object> days) => jsonEncode({'code': 200, 'data': days});

// Real AlAdhan values (method 0) around Lebanon's 2027 clock change.
final _beirut = _body([
  _day('27-03-2027', '2027-03-27T04:19:00+02:00', '2027-03-27T05:33:00+02:00'),
  _day('28-03-2027', '2027-03-28T05:17:00+03:00', '2027-03-28T06:31:00+03:00'),
]);

Matcher _throwsProblem(PrayerApiProblem problem) => throwsA(
  isA<PrayerApiException>().having((e) => e.problem, 'problem', problem),
);

void main() {
  test('clock changes give correct instants', () {
    final month = parsePrayerMonth(_beirut);
    expect(month.timeZone, 'Asia/Beirut');
    expect(month.days[0].fajr, DateTime.utc(2027, 3, 27, 2, 19));
    // The wall clock jumps by almost an hour; the real gap is 2 min under 24 h.
    expect(
      month.days[1].fajr.difference(month.days[0].fajr),
      const Duration(hours: 23, minutes: 58),
    );
  });

  test('rejects data that could produce a wrong alarm', () {
    for (final bad in [
      '<html>',
      '{}',
      _body([]),
      _body([_day('27-03-2027', '04:19 (EET)', '05:33 (EET)')]),
      _body([_day('27-03-2027', '2027-03-27T04:19:00', '2027-03-27T05:33:00')]),
      _body([
        _day(
          '27-03-2027',
          '2027-03-27T06:00:00+02:00',
          '2027-03-27T05:33:00+02:00',
        ),
      ]),
    ]) {
      expect(
        () => parsePrayerMonth(bad),
        _throwsProblem(PrayerApiProblem.badResponse),
        reason: bad,
      );
    }
  });

  test('sends rounded coordinates and the Jafari method by default', () async {
    late Uri sent;
    final api = PrayerApi(
      MockClient((request) async {
        sent = request.url;
        return http.Response(_beirut, 200);
      }),
    );
    await api.month(
      const Place.at(33.893791, 35.501777, 'Home'),
      year: 2027,
      month: 3,
    );
    expect(sent.path, '/v1/calendar/2027/3');
    expect(sent.queryParameters, {
      'latitude': '33.89',
      'longitude': '35.50',
      'method': '0',
      'iso8601': 'true',
    });
  });

  test('reports server and network problems separately', () async {
    Future<PrayerMonth> call(MockClient client) =>
        PrayerApi(client)
            .month(const Place.city('Beirut', 'Lebanon'), year: 2027, month: 3);
    await expectLater(
      call(MockClient((_) async => http.Response('', 503))),
      _throwsProblem(PrayerApiProblem.busy),
    );
    await expectLater(
      call(MockClient((_) async => http.Response('', 400))),
      _throwsProblem(PrayerApiProblem.rejected),
    );
    await expectLater(
      call(MockClient((_) async => throw http.ClientException('no network'))),
      _throwsProblem(PrayerApiProblem.offline),
    );
  });
}
