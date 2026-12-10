import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:null_direction/data/repositories/app_repository.dart';
import 'package:null_direction/domain/models/app_user.dart';
import 'package:null_direction/domain/models/hazard_marker.dart';
import 'package:null_direction/domain/models/location_snapshot.dart';
import 'package:null_direction/domain/models/news_item.dart';

class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({
    required this._repository,
    required this._user,
  });

  final AppRepository _repository;
  final AppUser _user;

  AppUser get user => _user;

  LocationSnapshot? _currentLocation;
  LocationSnapshot? get currentLocation => _currentLocation;

  String? _locationError;
  String? get locationError => _locationError;

  bool _isLocating = false;
  bool get isLocating => _isLocating;

  bool _autoSyncEnabled = true;
  bool get autoSyncEnabled => _autoSyncEnabled;

  DateTime? _lastSyncedAt;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  int _syncCount = 0;
  int get syncCount => _syncCount;

  String? _syncError;
  String? get syncError => _syncError;

  bool _isSyncingPosition = false;
  bool get isSyncingPosition => _isSyncingPosition;

  List<HazardMarker> _hazards = const [];
  List<HazardMarker> get hazards => _hazards;

  bool _isLoadingHazards = false;
  bool get isLoadingHazards => _isLoadingHazards;

  String? _hazardsError;
  String? get hazardsError => _hazardsError;

  DateTime? _hazardsDownloadedAt;
  DateTime? get hazardsDownloadedAt => _hazardsDownloadedAt;

  List<NewsItem> _news = const [];
  List<NewsItem> get news => _news;

  bool _isLoadingNews = false;
  bool get isLoadingNews => _isLoadingNews;

  String? _newsError;
  String? get newsError => _newsError;

  Timer? _autoSyncTimer;
  bool _disposed = false;

  Future<void> initialize() async {
    await Future.wait([
      refreshLocationAndSync(),
      downloadHazards(),
    ]);
    await loadNews();
    _startAutoSyncTimer();
  }

  void _startAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_autoSyncEnabled && !_disposed) {
        refreshLocationAndSync();
      }
    });
  }

  void setAutoSync(bool enabled) {
    _autoSyncEnabled = enabled;
    notifyListeners();
    if (enabled) {
      refreshLocationAndSync();
    }
  }

  Future<void> refreshLocationAndSync() async {
    if (_isLocating || _disposed) return;

    _isLocating = true;
    _locationError = null;
    notifyListeners();

    try {
      final snapshot = await _repository.captureLocation();
      if (_disposed) return;
      _currentLocation = snapshot;
      _isLocating = false;
      notifyListeners();

      if (_autoSyncEnabled) {
        await sendCurrentPositionToServer();
      }
    } catch (e) {
      if (_disposed) return;
      _locationError = e.toString();
      _isLocating = false;
      notifyListeners();
    }
  }

  Future<bool> sendCurrentPositionToServer() async {
    final loc = _currentLocation;
    if (loc == null || _isSyncingPosition || _disposed) return false;

    _isSyncingPosition = true;
    _syncError = null;
    notifyListeners();

    try {
      await _repository.uploadPosition(user: _user, location: loc);
      if (_disposed) return true;
      _lastSyncedAt = DateTime.now();
      _syncCount += 1;
      return true;
    } catch (e) {
      if (_disposed) return false;
      _syncError = e.toString();
      return false;
    } finally {
      if (!_disposed) {
        _isSyncingPosition = false;
        notifyListeners();
      }
    }
  }

  Future<void> downloadHazards() async {
    if (_isLoadingHazards || _disposed) return;

    _isLoadingHazards = true;
    _hazardsError = null;
    notifyListeners();

    try {
      final downloaded = await _repository.downloadHazards();
      if (_disposed) return;
      _hazards = downloaded;
      _hazardsDownloadedAt = DateTime.now();
    } catch (e) {
      if (_disposed) return;
      _hazardsError = e.toString();
    } finally {
      if (!_disposed) {
        _isLoadingHazards = false;
        notifyListeners();
      }
    }
    if (_hazardsError == null && !_disposed) {
      await loadNews();
    }
  }

  Future<void> loadNews() async {
    if (_isLoadingNews || _disposed) return;

    _isLoadingNews = true;
    _newsError = null;
    notifyListeners();

    List<NewsItem> adminNews = const [];
    String? firestoreError;

    try {
      adminNews = await _repository.fetchNews();
    } catch (e) {
      firestoreError = e.toString();
    }

    final loc = _currentLocation;
    NewsItem? weatherAdvisory;
    try {
      weatherAdvisory = await _repository.fetchLiveWeatherAdvisory(
        latitude: loc?.latitude ?? 3.0715,
        longitude: loc?.longitude ?? 101.5002,
        locationName: loc?.locationName ?? 'Shah Alam, Selangor',
      );
    } catch (_) {
      weatherAdvisory = null;
    }

    if (_disposed) return;

    final hazardBulletins = _hazards.take(5).map((h) {
      final lower = h.hazardType.toLowerCase();
      final severity = (lower.contains('flood') ||
              lower.contains('landslide') ||
              lower.contains('closure'))
          ? 'critical'
          : 'warning';
      return NewsItem(
        id: 'hazard_${h.id}',
        title: '${h.hazardType} Reported — ${h.locationName}',
        summary: h.description,
        category: 'Hazard Alert',
        severity: severity,
        publishedBy: h.reportedBy,
        publishedAt: h.reportedAt,
      );
    }).toList();

    final combined = <NewsItem>[
      ...adminNews,
      ...? (weatherAdvisory != null ? [weatherAdvisory] : null),
      ...hazardBulletins,
    ];

    _news = combined;
    if (combined.isEmpty && firestoreError != null) {
      _newsError = firestoreError;
    }
    _isLoadingNews = false;
    notifyListeners();
  }

  Future<String> resolveAddress(double lat, double lng) {
    return _repository.reverseGeocode(lat, lng);
  }

  List<LocationSnapshot> get insertedLocations {
    final seen = <String>{};
    final items = <LocationSnapshot>[];

    if (_currentLocation != null) {
      final key = _currentLocation!.locationName.trim().toLowerCase();
      if (key.isNotEmpty && seen.add(key)) {
        items.add(_currentLocation!);
      }
    }

    for (final h in _hazards) {
      final key = h.locationName.trim().toLowerCase();
      if (key.isNotEmpty && seen.add(key)) {
        items.add(
          LocationSnapshot(
            latitude: h.latitude,
            longitude: h.longitude,
            locationName: h.locationName,
            capturedAt: h.reportedAt,
          ),
        );
      }
    }
    return items;
  }

  Future<LocationSnapshot?> lookupLocationByName(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    for (final item in insertedLocations) {
      if (item.locationName.toLowerCase().contains(lower)) {
        return item;
      }
    }

    return _repository.geocodeLocation(trimmed);
  }

  Future<List<LocationSnapshot>> searchLocations(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final lower = trimmed.toLowerCase();
    final seen = <String>{};
    final combined = <LocationSnapshot>[];

    for (final item in insertedLocations) {
      if (item.locationName.toLowerCase().contains(lower)) {
        final key = item.locationName.trim().toLowerCase();
        if (seen.add(key)) {
          combined.add(item);
        }
      }
    }

    final remote = await _repository.searchLocations(trimmed);
    for (final item in remote) {
      final key = item.locationName.trim().toLowerCase();
      if (seen.add(key)) {
        combined.add(item);
      }
    }
    return combined;
  }

  Future<HazardMarker> submitCrowdsourcedHazard({
    required String hazardType,
    required String locationName,
    required String description,
    required double latitude,
    required double longitude,
  }) async {
    final created = await _repository.submitHazard(
      hazardType: hazardType,
      locationName: locationName,
      description: description,
      latitude: latitude,
      longitude: longitude,
      reportedBy: _user.realName,
      reportedByUid: _user.id,
    );
    await downloadHazards();
    await loadNews();
    return created;
  }

  Future<void> deleteHazard(String hazardId) async {
    await _repository.deleteHazard(hazardId);
    _hazards = _hazards.where((h) => h.id != hazardId).toList();
    await loadNews();
  }

  @override
  void dispose() {
    _disposed = true;
    _autoSyncTimer?.cancel();
    super.dispose();
  }
}
