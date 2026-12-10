import 'package:null_direction/data/services/firebase_backend_service.dart';
import 'package:null_direction/data/services/location_service.dart';
import 'package:null_direction/data/services/news_feed_service.dart';
import 'package:null_direction/domain/models/app_user.dart';
import 'package:null_direction/domain/models/hazard_marker.dart';
import 'package:null_direction/domain/models/location_snapshot.dart';
import 'package:null_direction/domain/models/news_item.dart';

class AppRepository {
  AppRepository({
    required this._backendService,
    required this._locationService,
    NewsFeedService? newsFeedService,
  }) : _newsFeedService = newsFeedService ?? NewsFeedService();

  final FirebaseBackendService _backendService;
  final LocationService _locationService;
  final NewsFeedService _newsFeedService;

  Future<AppUser?> restoreSession() => _backendService.restoreCurrentUser();

  Future<AppUser> login({
    required String email,
    required String password,
  }) {
    return _backendService.login(email: email, password: password);
  }

  Future<AppUser> register({
    required String email,
    required String password,
    required String realName,
  }) {
    return _backendService.register(
      email: email,
      password: password,
      realName: realName,
    );
  }

  Future<void> logout() => _backendService.logout();

  Future<LocationSnapshot> captureLocation() =>
      _locationService.getCurrentLocation();

  Future<String> reverseGeocode(double lat, double lng) =>
      _locationService.reverseGeocode(lat, lng);

  Future<LocationSnapshot?> geocodeLocation(String query) =>
      _locationService.geocodeLocation(query);

  Future<List<LocationSnapshot>> searchLocations(String query) =>
      _locationService.searchLocations(query);

  Future<void> uploadPosition({
    required AppUser user,
    required LocationSnapshot location,
  }) {
    return _backendService.sendUserPosition(
      user: user,
      latitude: location.latitude,
      longitude: location.longitude,
      locationName: location.locationName,
    );
  }

  Future<List<HazardMarker>> downloadHazards() =>
      _backendService.fetchHazards();

  Future<HazardMarker> submitHazard({
    required String hazardType,
    required String locationName,
    required String description,
    required double latitude,
    required double longitude,
    required String reportedBy,
    required String reportedByUid,
  }) {
    return _backendService.reportHazard(
      hazardType: hazardType,
      locationName: locationName,
      description: description,
      latitude: latitude,
      longitude: longitude,
      reportedBy: reportedBy,
      reportedByUid: reportedByUid,
    );
  }

  Future<void> deleteHazard(String hazardId) =>
      _backendService.deleteHazard(hazardId);

  Future<List<NewsItem>> fetchNews() => _backendService.fetchNews();

  Future<NewsItem?> fetchLiveWeatherAdvisory({
    required double latitude,
    required double longitude,
    required String locationName,
  }) {
    return _newsFeedService.fetchLocalWeatherAdvisory(
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
    );
  }
}
