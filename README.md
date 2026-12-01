# NullDirection (ICT602 Mobile Technology Group Project)

**Group:** NULL  
**Programme Code:** CS266  
**Repository:** https://github.com/M-MECH4/NullDirection  
**Firebase Project:** `nulldirectiondb` (Cloud Firestore Enterprise `nulldirection-db` in `asia-southeast1`)  
**Web Operations Console:** https://nulldirectiondb.web.app  

## Team Members
| Name | Student Number | Role |
| --- | --- | --- |
| MUHAMAD AMSYAR IRFAN BIN MOHD AZMI | 2024206188 | Mobile App Architecture & Telemetry |
| MUHAMMAD NUR AFIFI BIN SAIFUL BAHERAN | 2024243482 | Server-Side Web Operations & Firestore |
| MUHAMMAD IMAN BIN HAIRUL AKMAL | 2024679988 | Map Markers, UI/UX & Documentation |

---

## Features & Architecture

### 1. Android Mobile Application (`lib/`)
Built with **Flutter**, **Firebase Authentication**, **Cloud Firestore**, and **OpenStreetMap (`flutter_map`)**:
- **User Authentication & Real-Name Greeting:** Email/password sign-in and registration backed by Firebase Auth and `users/{uid}` profiles, greeting users by their full real name on the Home screen.
- **Live Location & Automatic GPS Telemetry:** Reverse-geocodes GPS coordinates (`geolocator`, `geocoding`, and OpenStreetMap Nominatim fallback) and automatically uploads position snapshots (`userRealName`, `locationName`, `latitude`, `longitude`, device `userAgent`, and server timestamp) to Cloud Firestore `user_positions` on login and every 30 seconds.
- **Downloadable Hazard Map & Crowdsourcing:** Downloads hazard markers from Cloud Firestore `hazards` onto an interactive OpenStreetMap view with category filter chips. Tapping any marker shows **hazard type**, **date & time reported**, **reporter name**, description, and GPS coordinates.
- **Quick-Fill & Current Location Detection:** When reporting a hazard, users can tap **Detect Current Location**, choose from **Quick-Fill Inserted Locations** chips, or type any location name and tap **Fill GPS** to resolve coordinates and center the map pin.
- **Delete Dropped Markers:** Reporters (and Admins) can delete hazard markers directly from the marker details sheet in the Android app.
- **Latest News & Advisories:** Displays real-time safety advisories downloaded from Cloud Firestore `news`.
- **Custom Branding & About Screen:** Custom navy/teal/amber theme, `NullDirection` title bar, custom launcher icons, Group/Student details, copyright statement, and clickable GitHub URL.

### 2. Web Server-Side Operations Console (`hosting/public/`)
Hosted on **Firebase Hosting** (`https://nulldirectiondb.web.app`) using **Firebase Modular Web SDK**, **Cloud Firestore**, and **Leaflet**:
- **Firebase Hosting Auto-Config:** Loads project configuration at runtime via `/__/firebase/init.json` so no Firebase API keys are committed to source control.
- **Administrator Hazard Input:** Input hazard type, location name, description, and GPS coordinates—with interactive **click-on-map** pin placement, **Detect Current Location**, **Quick-Fill from Inserted Locations**, and **Quick-Fill GPS** lookup.
- **Live User GPS Reports Table:** Real-time `onSnapshot` table listing **Name of User**, **Time / Date Reported**, **`User-Agent`**, **User Location**, and **GPS Coordinates**, with search filtering.
- **Remove Dropped Markers:** Remove hazards directly from the Leaflet map popup or the **Known Hazards Registry** table.
- **News Delivery Tab:** Publish and delete safety advisories synced directly to mobile users.

### 3. Cloud Firestore Collections & Security (`firestore.rules`)
- `users/{uid}` — User profiles (`uid`, `realName`, `email`, `role`, `createdAt`), readable by owner or admin; prevents client self-escalation to `admin`.
- `hazards/{hazardId}` — Crowdsourced and official hazard markers, readable by authenticated users, deletable by the original reporter or admin.
- `user_positions/{positionId}` — Append-only GPS telemetry snapshots, readable by the owning user or admin.
- `news/{newsId}` — Safety advisories, readable by authenticated users and managed by admins.

---

## Project Structure

```text
lib/
├── config/app_config.dart          # App branding, Group NULL / CS266 metadata
├── data/
│   ├── repositories/               # AppRepository
│   └── services/                   # FirebaseBackendService, LocationService
├── domain/models/                  # AppUser, HazardMarker, NewsItem, LocationSnapshot
└── ui/
    ├── core/                       # AppTheme, HazardVisual styling
    └── features/                   # Auth, Home, Hazard Map, Report Hazard, News, About
hosting/public/                     # Firebase Hosting Web Operations Console
docs/WRITTEN_REPORT.md              # ICT602 written report (Target Users & Mobile Characteristics)
firestore.rules                     # Cloud Firestore Security Rules
firestore.indexes.json              # Firestore Enterprise indexes (nulldirection-db)
firebase.json                       # Firebase Hosting, Firestore, and Auth config
```

---

## Setup & Deployment

### 1. Deploy Firestore Rules, Indexes, Auth & Hosting
```bash
npx -y firebase-tools@latest login
npx -y firebase-tools@latest deploy --project nulldirectiondb
```

### 2. Create & Promote an Admin Account
1. Register a user account in the Android app or at **https://nulldirectiondb.web.app**.
2. Open the Firebase Console (`nulldirectiondb` → Firestore database `nulldirection-db`) and set `role` to `"admin"` on that user's `users/{uid}` document.
3. Sign in at **https://nulldirectiondb.web.app** with the admin account and click **Seed Sample Data** if desired.

### 3. Configure Local Firebase Files & Run the Flutter Android App
`android/app/google-services.json` and `lib/firebase_options.dart` are excluded from GitHub (see `.example` templates). After cloning:
```bash
npx -y firebase-tools@latest apps:sdkconfig ANDROID <ANDROID_APP_ID> --project nulldirectiondb --out android/app/google-services.json
flutterfire configure --project=nulldirectiondb
flutter pub get
flutter run
```

### 4. Verification
```bash
flutter analyze
flutter test
flutter build apk --debug
```
