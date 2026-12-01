import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../config/app_config.dart';
import '../../domain/models/news_item.dart';

class NewsFeedService {
  NewsFeedService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<NewsItem?> fetchLocalWeatherAdvisory({
    required double latitude,
    required double longitude,
    required String locationName,
  }) async {
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': latitude.toStringAsFixed(4),
        'longitude': longitude.toStringAsFixed(4),
        'current': 'temperature_2m,precipitation,weather_code,wind_speed_10m',
        'timezone': 'auto',
      });

      final response = await _client.get(uri, headers: {
        'User-Agent': '${AppConfig.appName}/${AppConfig.appVersion}',
      }).timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final current = data['current'] as Map<String, dynamic>?;
      if (current == null) return null;

      final temp = (current['temperature_2m'] as num?)?.toDouble() ?? 0;
      final precip = (current['precipitation'] as num?)?.toDouble() ?? 0;
      final wind = (current['wind_speed_10m'] as num?)?.toDouble() ?? 0;
      final code = (current['weather_code'] as num?)?.toInt() ?? 0;

      final condition = _describeWmoCode(code);
      final severity = _severityFor(code, precip, wind);
      final shortPlace = _shortenLocation(locationName);
      final advice = severity == 'critical'
          ? 'High flood or storm risk on roads. Avoid low-lying routes and check hazard pins before travelling.'
          : severity == 'warning'
              ? 'Wet roads or reduced visibility possible. Drive cautiously and watch for water pooling.'
              : 'Weather conditions are favorable for travel. Stay alert for crowdsourced road hazards.';

      return NewsItem(
        id: 'weather_live',
        title: 'Weather & Road Advisory — $shortPlace',
        summary:
            '$condition • ${temp.toStringAsFixed(1)}°C • Rain ${precip.toStringAsFixed(1)} mm • Wind ${wind.toStringAsFixed(1)} km/h. $advice',
        category: 'Weather Bulletin',
        severity: severity,
        publishedBy: 'Open-Meteo Live Feed',
        publishedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  String _shortenLocation(String raw) {
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'Current Area';
    if (parts.length == 1) return parts.first;
    return '${parts[0]}, ${parts[1]}';
  }

  String _severityFor(int code, double precip, double wind) {
    if (code >= 95 || precip >= 10 || wind >= 45) return 'critical';
    if (code >= 51 || precip > 0.2 || code == 45 || code == 48 || wind >= 25) {
      return 'warning';
    }
    return 'info';
  }

  String _describeWmoCode(int code) {
    if (code == 0) return 'Clear sky';
    if (code <= 3) return 'Partly cloudy';
    if (code == 45 || code == 48) return 'Foggy visibility';
    if (code >= 51 && code <= 57) return 'Light drizzle';
    if (code >= 61 && code <= 67) return 'Rain';
    if (code >= 80 && code <= 82) return 'Rain showers';
    if (code >= 95) return 'Thunderstorm';
    return 'Variable weather';
  }
}
