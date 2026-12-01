# NullDirection (ICT602 Mobile Technology Group Project)

**Group:** NULL  
**Programme Code:** CS266  
**Repository:** https://github.com/M-MECH4/NullDirection  
**Firebase Project:** `nulldirectiondb` (Cloud Firestore Enterprise `nulldirection-db` in `asia-southeast1`)  
**Web Operations Console:** https://nulldirectiondb.web.app  

## Team Members
| Name | Student Number |
| --- | --- |
| MUHAMAD AMSYAR IRFAN BIN MOHD AZMI | 2024206188 |
| MUHAMMAD NUR AFIFI BIN SAIFUL BAHERAN | 2024243482 |
| MUHAMMAD IMAN BIN HAIRUL AKMAL | 2024679988 |

---

## Project Architecture

1. **Android Mobile Application (`lib/`)** — Flutter + Firebase Auth + Cloud Firestore + OpenStreetMap (`flutter_map`)
   - Firebase Email/Password authentication with real-name profile storage (`users/{uid}`) and personalized welcome greeting
   - Live GPS coordinate & reverse-geocoded location display + automatic GPS telemetry upload to Cloud Firestore (`user_positions` with `User-Agent`, timestamp, location name, and coordinates)
   - Crowdsourced hazard reporting (`hazards`) + downloadable hazard markers on OpenStreetMap showing hazard type, date/time reported, and reporter name
   - Quick-fill from inserted locations & one-tap current location detection
   - Latest news & advisories feed (`news`)
   - Customized theme colors, `NullDirection` title bar, custom launcher icons, and About page with Group/Student details, copyright, and clickable GitHub URL

2. **Web Server-Side Operations Console (`hosting/public/`)** — Firebase Hosting + Cloud Firestore + Leaflet
   - Live interactive OpenStreetMap console (`https://nulldirectiondb.web.app`)
   - Administrator Hazard Input form (hazard type, location, description, GPS coordinates, map click-to-pick, quick-fill from inserted locations, and browser location detection)
   - Live User GPS Reports table listing User Name, Time/Date Reported, `User-Agent`, User Location, and GPS Coordinates
   - News Delivery tab to publish advisories directly to Cloud Firestore

---

## Setup & Deployment

### 1. Deploy Firestore Rules, Indexes, Auth & Hosting
```bash
npx -y firebase-tools@latest login
npx -y firebase-tools@latest deploy
```

### 2. Enable Admin Access for Your Account
Sign up or sign in on the Web Console (`https://nulldirectiondb.web.app`) or Android app, then set `role: "admin"` on your `users/{uid}` document in the Firebase Firestore Console (`nulldirection-db`).

### 3. Configure Local Firebase Files & Run the Flutter Android App
`android/app/google-services.json` and `lib/firebase_options.dart` are excluded from GitHub (see `.example` templates). After cloning, fetch or generate them from your Firebase project:
```bash
npx -y firebase-tools@latest apps:sdkconfig ANDROID <ANDROID_APP_ID> --project nulldirectiondb --out android/app/google-services.json
flutterfire configure --project=nulldirectiondb
flutter pub get
flutter run
```
