import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:null_direction/config/app_config.dart';
import 'package:null_direction/data/repositories/app_repository.dart';
import 'package:null_direction/data/services/firebase_backend_service.dart';
import 'package:null_direction/data/services/location_service.dart';
import 'package:null_direction/data/services/news_feed_service.dart';
import 'package:null_direction/domain/models/app_user.dart';
import 'package:null_direction/domain/models/hazard_marker.dart';
import 'package:null_direction/domain/models/location_snapshot.dart';
import 'package:null_direction/domain/models/news_item.dart';
import 'package:null_direction/ui/core/app_theme.dart';
import 'package:null_direction/ui/features/about/views/about_screen.dart';
import 'package:null_direction/ui/features/auth/view_models/auth_view_model.dart';
import 'package:null_direction/ui/features/auth/views/login_screen.dart';
import 'package:null_direction/ui/features/home/view_models/dashboard_view_model.dart';
import 'package:null_direction/ui/features/home/views/home_screen.dart';
import 'package:null_direction/ui/features/map/views/hazard_map_screen.dart';
import 'package:null_direction/ui/features/map/views/report_hazard_screen.dart';

class _FakeLocationService extends LocationService {
  _FakeLocationService({super.client});

  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    return LocationSnapshot(
      latitude: 3.0715,
      longitude: 101.5002,
      locationName: 'FSKM, UiTM Shah Alam, Selangor',
      capturedAt: DateTime(2026, 12, 1, 20, 30),
    );
  }
}

class _FakeNewsFeedService extends NewsFeedService {
  @override
  Future<NewsItem?> fetchLocalWeatherAdvisory({
    required double latitude,
    required double longitude,
    required String locationName,
  }) async {
    return NewsItem(
      id: 'weather_live',
      title: 'Weather & Road Advisory — Shah Alam',
      summary: 'Partly cloudy • 27.0°C • Rain 0.0 mm.',
      category: 'Weather Bulletin',
      severity: 'info',
      publishedBy: 'Open-Meteo Live Feed',
      publishedAt: DateTime(2026, 12, 2, 1, 40),
    );
  }
}

class _FakeFirebaseBackendService extends FirebaseBackendService {
  _FakeFirebaseBackendService()
      : super(userAgent: 'NullDirection/1.0.0 (Android 14; TestDevice; Flutter)');

  bool positionUploaded = false;
  String? lastUserAgent;
  String? lastReportedName;
  final List<HazardMarker> _hazards = [
    HazardMarker(
      id: 'h1',
      hazardType: 'Flash Flood',
      locationName: 'Persiaran Kayangan, Seksyen 7',
      description: 'Water rising',
      latitude: 3.0738,
      longitude: 101.4917,
      reportedBy: 'Admin',
      reportedByUid: 'admin-uid',
      sourceRole: 'admin',
      reportedAt: DateTime(2026, 12, 1, 20, 0),
    ),
  ];

  @override
  Future<AppUser?> restoreCurrentUser() async => null;

  @override
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    return AppUser(
      id: 'uid-1',
      realName: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      email: email,
    );
  }

  @override
  Future<void> sendUserPosition({
    required AppUser user,
    required double latitude,
    required double longitude,
    required String locationName,
  }) async {
    positionUploaded = true;
    lastUserAgent = await getUserAgent();
    lastReportedName = user.realName;
  }

  @override
  Future<List<HazardMarker>> fetchHazards() async => List.of(_hazards);

  @override
  Future<void> deleteHazard(String hazardId) async {
    _hazards.removeWhere((h) => h.id == hazardId);
  }

  @override
  Future<List<NewsItem>> fetchNews() async => const [];
}

void main() {
  test('FirebaseBackendService fake authenticates, logs User-Agent, and fetches hazards', () async {
    final backend = _FakeFirebaseBackendService();
    final user = await backend.login(
      email: 'amsyar@uitm.edu.my',
      password: 'password123',
    );
    expect(user.realName, 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI');

    await backend.sendUserPosition(
      user: user,
      latitude: 3.0715,
      longitude: 101.5002,
      locationName: 'UiTM Shah Alam',
    );
    expect(backend.positionUploaded, isTrue);
    expect(backend.lastUserAgent, contains('NullDirection'));
    expect(backend.lastReportedName, 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI');

    final hazards = await backend.fetchHazards();
    expect(hazards.length, 1);
    expect(hazards.first.hazardType, 'Flash Flood');

    await backend.deleteHazard('h1');
    expect(await backend.fetchHazards(), isEmpty);
  });

  testWidgets('AboutScreen renders Group NULL, CS266, all developers, and GitHub URL', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: const Scaffold(body: AboutScreen()),
      ),
    );

    expect(find.text(AppConfig.appName), findsOneWidget);
    expect(find.textContaining('Group: NULL'), findsOneWidget);
    expect(find.textContaining('Programme Code: CS266'), findsOneWidget);
    expect(find.text('MUHAMAD AMSYAR IRFAN BIN MOHD AZMI'), findsOneWidget);
    expect(find.text('Student Number: 2024206188'), findsOneWidget);
    expect(find.text('MUHAMMAD NUR AFIFI BIN SAIFUL BAHERAN'), findsOneWidget);
    expect(find.text('Student Number: 2024243482'), findsOneWidget);
    expect(find.text('MUHAMMAD IMAN BIN HAIRUL AKMAL'), findsOneWidget);
    expect(find.text('Student Number: 2024679988'), findsOneWidget);

    await tester.scrollUntilVisible(find.text(AppConfig.githubUrl), 200);
    expect(find.text(AppConfig.githubUrl), findsOneWidget);
    expect(find.text(AppConfig.copyrightStatement), findsOneWidget);
  });

  testWidgets('HomeScreen greets user by real name and auto-syncs GPS location', (tester) async {
    final backend = _FakeFirebaseBackendService();
    final repo = AppRepository(
      backendService: backend,
      locationService: _FakeLocationService(),
      newsFeedService: _FakeNewsFeedService(),
    );

    const user = AppUser(
      id: 'uid-1',
      realName: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      email: 'amsyar@uitm.edu.my',
    );

    final vm = DashboardViewModel(repository: repo, user: user);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: Scaffold(
          body: HomeScreen(
            viewModel: vm,
            onOpenMap: () {},
            onOpenNews: () {},
            onReportHazard: () {},
          ),
        ),
      ),
    );

    await vm.refreshLocationAndSync();
    await tester.pumpAndSettle();

    expect(find.text('Welcome, MUHAMAD AMSYAR IRFAN BIN MOHD AZMI!'), findsOneWidget);
    expect(find.text('FSKM, UiTM Shah Alam, Selangor'), findsOneWidget);
    expect(find.text('3.071500, 101.500200'), findsOneWidget);
    expect(backend.positionUploaded, isTrue);

    vm.dispose();
  });

  testWidgets('LoginScreen shows NullDirection title and Firebase Auth form', (tester) async {
    final repo = AppRepository(
      backendService: _FakeFirebaseBackendService(),
      locationService: _FakeLocationService(),
    );
    final authVm = AuthViewModel(repository: repo);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: LoginScreen(viewModel: authVm),
      ),
    );

    expect(find.text(AppConfig.appName), findsWidgets);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
    expect(find.textContaining('nulldirectiondb'), findsOneWidget);
  });

  testWidgets('ReportHazardScreen supports quick-fill from inserted locations and detecting current location', (tester) async {
    final backend = _FakeFirebaseBackendService();
    final repo = AppRepository(
      backendService: backend,
      locationService: _FakeLocationService(),
    );

    const user = AppUser(
      id: 'uid-1',
      realName: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      email: 'amsyar@uitm.edu.my',
    );
    final vm = DashboardViewModel(repository: repo, user: user);
    await vm.downloadHazards();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: ReportHazardScreen(viewModel: vm),
      ),
    );
    await tester.pump();

    expect(find.text('Detect Current Location'), findsOneWidget);
    expect(find.text('Quick-Fill Inserted Locations'), findsOneWidget);
    expect(find.text('Persiaran Kayangan, Seksyen 7'), findsOneWidget);

    await tester.tap(find.text('Persiaran Kayangan, Seksyen 7'));
    await tester.pump();
    expect(find.text('3.07380, 101.49170'), findsOneWidget);

    await tester.tap(find.text('Detect Current Location'));
    await tester.pump();
    expect(find.text('3.07150, 101.50020'), findsOneWidget);

    vm.dispose();
  });

  test('DashboardViewModel.loadNews combines weather bulletin and hazard alerts', () async {
    final repo = AppRepository(
      backendService: _FakeFirebaseBackendService(),
      locationService: _FakeLocationService(),
      newsFeedService: _FakeNewsFeedService(),
    );
    const user = AppUser(
      id: 'uid-1',
      realName: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      email: 'amsyar@uitm.edu.my',
    );
    final vm = DashboardViewModel(repository: repo, user: user);

    await vm.downloadHazards();
    await vm.loadNews();

    expect(vm.news.any((n) => n.category == 'Weather Bulletin'), isTrue);
    expect(vm.news.any((n) => n.category == 'Hazard Alert'), isTrue);

    vm.dispose();
  });

  test('LocationService.searchLocations parses Nominatim results', () async {
    final mockClient = MockClient((request) async {
      expect(request.url.host, 'nominatim.openstreetmap.org');
      expect(request.url.queryParameters['q'], 'UiTM Jasin');
      return http.Response(
        jsonEncode([
          {
            'lat': '2.2243',
            'lon': '102.4563',
            'display_name': 'Kolej UiTM Jasin, Merlimau, Malacca',
          },
        ]),
        200,
      );
    });

    final service = LocationService(client: mockClient);
    final results = await service.searchLocations('UiTM Jasin');
    expect(results.length, 1);
    expect(results.first.locationName, 'Kolej UiTM Jasin, Merlimau, Malacca');
    expect(results.first.latitude, closeTo(2.2243, 0.0001));
  });

  testWidgets('HazardMapScreen searches location and displays Report Here action', (tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        jsonEncode([
          {
            'lat': '2.2243',
            'lon': '102.4563',
            'display_name': 'Kolej UiTM Jasin, Malacca',
          },
        ]),
        200,
      );
    });

    final repo = AppRepository(
      backendService: _FakeFirebaseBackendService(),
      locationService: _FakeLocationService(client: mockClient),
      newsFeedService: _FakeNewsFeedService(),
    );
    const user = AppUser(
      id: 'uid-1',
      realName: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      email: 'amsyar@uitm.edu.my',
    );
    final vm = DashboardViewModel(repository: repo, user: user);
    await vm.downloadHazards();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: Scaffold(body: HazardMapScreen(viewModel: vm)),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.byType(TextField),
      'Kolej UiTM Jasin',
    );
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    expect(find.text('Kolej UiTM Jasin, Malacca'), findsWidgets);
    expect(find.text('Report Here'), findsOneWidget);

    vm.dispose();
  });
}
