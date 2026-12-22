# NullDirection — Road Hazard Map & GPS Telemetry Platform

![Flutter](https://img.shields.io/badge/Flutter-Android_App-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13+-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Firestore_%26_Hosting-FFCA28?logo=firebase&logoColor=black)
![OpenStreetMap](https://img.shields.io/badge/OpenStreetMap-flutter__map_%26_Leaflet-7EBC6F?logo=openstreetmap&logoColor=white)

A crowdsourced road hazard mapping app and real-time GPS telemetry operations console built for **ICT602 Mobile Technology** (Group NULL, CS266). The Android client runs on Flutter with OpenStreetMap, syncing live user locations, hazard pins, and weather/safety advisories through Cloud Firestore and a Firebase Hosting web console.

- **Web Operations Console:** [nulldirectiondb.web.app](https://nulldirectiondb.web.app)
- **Firebase Project:** `nulldirectiondb` (Cloud Firestore Enterprise `nulldirection-db` in `asia-southeast1`)

## Features

### Android Mobile Application (`lib/`)
- **Authentication & Real-Name Profiles:** Email/password registration and sign-in backed by Firebase Auth and `users/{uid}` profiles, greeting signed-in users by their full real name.
- **Automatic GPS Telemetry:** Reverse-geocodes device coordinates (`geolocator`, `geocoding`, and OpenStreetMap Nominatim fallback) and transmits position snapshots (`userRealName`, `locationName`, `latitude`, `longitude`, `userAgent`, server timestamp) to `user_positions` on sign-in and every 30 seconds.
- **Interactive Hazard Map & Location Search:** Renders Cloud Firestore `hazards` on OpenStreetMap (`flutter_map`) with category filter chips, location/address search via Nominatim, automatic camera fit to downloaded pins, a draggable downloaded-markers list sheet, and local JSON export (`nulldirection_hazards.json`).
- **Hazard Reporting & Deletion:** Report 8 hazard types (`Flash Flood`, `Road Closure`, `Landslide`, `Traffic Accident`, `Fallen Tree`, `Road Damage`, `Utility Outage`, `Other Hazard`) using **Detect Current Location**, **Quick-Fill Inserted Locations**, or manual address-to-GPS lookup. Reporters and admins can delete markers directly from the detail sheet.
- **Live Weather & Safety Advisories:** Merges Cloud Firestore `news` bulletins with live local weather advisories from the Open-Meteo API (`temperature_2m`, precipitation, wind speed, and WMO weather codes).
- **About & Branding:** Custom navy/teal/amber theme, launcher icon, group roster, copyright notice, and direct repository link.

### Web Operations Console (`hosting/public/`)
- **Runtime Firebase Auto-Config:** Bootstraps Firebase settings from `/__/firebase/init.json` on Firebase Hosting so API keys stay out of source control.
- **Live Operations Map & Search:** Leaflet + OpenStreetMap view showing admin hazards, crowd hazards, and live user positions, with location search and click-on-map coordinate capture.
- **Admin Hazard & News Publishing:** Publish or delete official hazard markers (with current-location detection and quick-fill presets) and push safety advisories directly to mobile clients.
- **Real-Time Telemetry Table:** Live `onSnapshot` table of mobile GPS check-ins showing user name, timestamp, device `User-Agent`, location name, and coordinates with search filtering.

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile Client** | Flutter, Dart SDK `^3.13.5`, `flutter_map ^8.3.2`, `geolocator ^14.1.2`, `geocoding ^5.0.1`, `device_info_plus`, `path_provider` |
| **Web Console** | HTML5, CSS3, Vanilla JavaScript, Firebase Modular Web SDK, Leaflet 1.9.4 |
| **Backend & Hosting** | Firebase Authentication, Cloud Firestore Enterprise (`nulldirection-db`), Firebase Hosting |
| **External APIs** | OpenStreetMap Tiles & Nominatim Geocoding, Open-Meteo Forecast API |

## Project Structure

```text
NullDirection/
├── lib/
│   ├── main.dart                           # App entry point & Firebase initialization
│   ├── config/app_config.dart              # App metadata, team roster & hazard types
│   ├── data/
│   │   ├── repositories/app_repository.dart
│   │   └── services/
│   │       ├── firebase_backend_service.dart
│   │       ├── location_service.dart       # GPS capture, reverse geocode & Nominatim search
│   │       └── news_feed_service.dart      # Live Open-Meteo weather advisories
│   ├── domain/models/                      # AppUser, HazardMarker, LocationSnapshot, NewsItem
│   └── ui/
│       ├── core/                           # AppTheme & HazardVisual styling
│       └── features/                       # auth, home, map, news, about & main_shell
├── hosting/public/                         # Firebase Hosting Web Operations Console (HTML/CSS/JS)
├── docs/WRITTEN_REPORT.md                  # ICT602 written report
├── test/widget_test.dart                   # Flutter widget tests
├── firestore.rules                         # Schema-validated Cloud Firestore security rules
├── firestore.indexes.json                  # Firestore Enterprise index definitions
└── firebase.json                           # Firebase Hosting, Firestore & Auth config
```

## Firestore Data Model & Security (`firestore.rules`)

| Collection | Access & Constraints |
| :--- | :--- |
| `users/{uid}` | Readable by owner or admin. Role is forced to `user` on create and locked against client self-escalation. Deletes disallowed. |
| `hazards/{hazardId}` | Readable by any authenticated user. Immutable after creation (`sourceRole`: `crowd` or admin-only `admin`). Deletable by the original reporter or an admin. |
| `user_positions/{positionId}` | Append-only GPS telemetry snapshots (`userId` must match `request.auth.uid`). Readable by owning user or admin; updates and deletes disallowed. |
| `news/{newsId}` | Readable by authenticated users; created and deleted by admins only (`severity`: `info`, `warning`, `critical`, `success`). |

## Getting Started

### 1. Deploy Firebase Backend & Web Console
```bash
npx -y firebase-tools@latest login
npx -y firebase-tools@latest deploy --project nulldirectiondb
```

### 2. Promote an Admin Account
1. Register an account in the Android app or at [nulldirectiondb.web.app](https://nulldirectiondb.web.app).
2. In the Firebase Console (`nulldirectiondb` -> Firestore database `nulldirection-db`), set `role` to `"admin"` on the user's `users/{uid}` document.
3. Sign in to the web console with that account (optional: click **Seed Sample Data**).

### 3. Configure Local Firebase Files & Run the Flutter App
`android/app/google-services.json` and `lib/firebase_options.dart` are git-ignored (templates are committed with `.example` extensions). Generate them after cloning:

```bash
npx -y firebase-tools@latest apps:sdkconfig ANDROID <ANDROID_APP_ID> --project nulldirectiondb --out android/app/google-services.json
flutterfire configure --project=nulldirectiondb
flutter pub get
flutter run
```

### 4. Analyze, Test & Build
```bash
flutter analyze
flutter test
flutter build apk --debug
```

## Team (Group NULL — CS266)

| Name | Student Number | Role |
| :--- | :--- | :--- |
| MUHAMAD AMSYAR IRFAN BIN MOHD AZMI | 2024206188 | Mobile App Architecture & Telemetry |
| MUHAMMAD NUR AFIFI BIN SAIFUL BAHERAN | 2024243482 | Server-Side Web Application & Firestore |
| MUHAMMAD IMAN BIN HAIRUL AKMAL | 2024679988 | Map Markers, UI/UX & Documentation |
