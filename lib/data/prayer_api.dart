import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/calendar_day.dart';

/// AlAdhan's Shia Ithna-Ashari (Jafari) method: FajrRise's default.
const jafariMethodId = 0;

class PrayerDay {
  PrayerDay({
    required this.day,
    required DateTime fajr,
    required DateTime sunrise,
  }) : fajr = fajr.toUtc(),
       sunrise = sunrise.toUtc();

  final CalendarDay day;

  /// Exact instants in UTC. The server applies the location's clock changes.
  final DateTime fajr;
  final DateTime sunrise;
}

/// Where to get prayer times for: a rounded position or a city.
///
/// A city is always looked up by name. AlAdhan answers city searches with the
/// right times but with placeholder coordinates (8.89, 7.78, in Nigeria), so
/// coordinates in its answers must never be used.
class Place {
  const Place.at(double this.latitude, double this.longitude, this.name)
    : city = null,
      country = null;
  const Place.city(String this.city, String this.country)
    : latitude = null,
      longitude = null,
      name = '$city, $country';

  final double? latitude;
  final double? longitude;
  final String? city;
  final String? country;
  final String name;

  /// Coordinates are rounded to two decimals (about 1 km) before they leave the
  /// device. That is precise enough for prayer times and hides the exact home.
  Map<String, String> get query => city != null
      ? {'city': city!, 'country': country!}
      : {
          'latitude': latitude!.toStringAsFixed(2),
          'longitude': longitude!.toStringAsFixed(2),
        };
}

class PrayerMonth {
  const PrayerMonth({required this.timeZone, required this.days});
  final String timeZone;
  final List<PrayerDay> days;
}

enum PrayerApiProblem { offline, busy, rejected, badResponse }

class PrayerApiException implements Exception {
  const PrayerApiException(this.problem, [this.detail = '']);
  final PrayerApiProblem problem;
  final String detail;

  @override
  String toString() => 'PrayerApiException(${problem.name}: $detail)';
}

class PrayerApi {
  PrayerApi(this._client, {this.timeout = const Duration(seconds: 20)});

  final http.Client _client;
  final Duration timeout;

  Future<PrayerMonth> month(
    Place place, {
    required int year,
    required int month,
    int methodId = jafariMethodId,
  }) => _get(
    '/v1/${place.city == null ? 'calendar' : 'calendarByCity'}/$year/$month',
    methodId,
    place.query,
  );

  Future<PrayerMonth> _get(
    String path,
    int methodId,
    Map<String, String> place,
  ) async {
    final uri = Uri.https('api.aladhan.com', path, {
      ...place,
      'method': '$methodId',
      'iso8601': 'true',
    });
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const PrayerApiException(PrayerApiProblem.offline, 'timeout');
    } on http.ClientException catch (e) {
      throw PrayerApiException(PrayerApiProblem.offline, e.message);
    }
    final status = response.statusCode;
    if (status == 429 || status >= 500) {
      throw PrayerApiException(PrayerApiProblem.busy, 'HTTP $status');
    }
    if (status != 200) {
      throw PrayerApiException(PrayerApiProblem.rejected, 'HTTP $status');
    }
    return parsePrayerMonth(utf8.decode(response.bodyBytes));
  }
}

/// Parses strictly. A wrong time is worse than a visible error, so anything
/// unexpected throws instead of being skipped.
PrayerMonth parsePrayerMonth(String body) {
  try {
    final data = (jsonDecode(body) as Map<String, dynamic>)['data'] as List;
    if (data.isEmpty) throw const FormatException('No days');
    final meta = (data.first as Map)['meta'] as Map;
    return PrayerMonth(
      timeZone: meta['timezone'] as String,
      days: [for (final entry in data) _parseDay(entry as Map)],
    );
  } on FormatException catch (e) {
    throw PrayerApiException(PrayerApiProblem.badResponse, e.message);
  } on TypeError catch (e) {
    throw PrayerApiException(PrayerApiProblem.badResponse, '$e');
  }
}

PrayerDay _parseDay(Map entry) {
  final date = ((entry['date'] as Map)['gregorian'] as Map)['date'] as String;
  final day = CalendarDay.parse(date.split('-').reversed.join('-'));
  final timings = entry['timings'] as Map;
  final fajr = _parseInstant(timings['Fajr'] as String);
  final sunrise = _parseInstant(timings['Sunrise'] as String);
  if (!fajr.isBefore(sunrise)) {
    throw FormatException('Fajr is not before sunrise on $day');
  }
  return PrayerDay(day: day, fajr: fajr, sunrise: sunrise);
}

DateTime _parseInstant(String text) {
  // Without an offset, Dart would silently assume the phone's time zone.
  if (!RegExp(r'T.*(Z|[+-]\d{2}:\d{2})$').hasMatch(text)) {
    throw FormatException('Time has no UTC offset', text);
  }
  return DateTime.parse(text);
}
