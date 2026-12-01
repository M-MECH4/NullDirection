# ICT602 Written Report — NullDirection

**Course:** ICT602 Mobile Technology  
**Group:** NULL  
**Programme Code:** CS266  
**Application Name:** NullDirection  
**GitHub Repository:** https://github.com/M-MECH4/NullDirection  

## Group Members
- **MUHAMAD AMSYAR IRFAN BIN MOHD AZMI** (`2024206188`)
- **MUHAMMAD NUR AFIFI BIN SAIFUL BAHERAN** (`2024243482`)
- **MUHAMMAD IMAN BIN HAIRUL AKMAL** (`2024679988`)

---

## 1. Application Context
**NullDirection** is an Android crowdsourced hazard awareness and live GPS telemetry system designed for daily commuters, university students, and local municipal/campus safety administrators. Urban and campus routes frequently experience sudden disruptions such as flash floods, fallen trees, road closures, and traffic accidents. NullDirection connects mobile users on the ground with a Firebase-powered cloud backend (**Firebase Authentication**, **Cloud Firestore Enterprise**, and **Firebase Hosting** with **Leaflet**), enabling two-way situational awareness:
- **Administrators** input official hazard markers (location, description, GPS coordinates) and publish safety advisories from the web server UI while monitoring incoming user GPS telemetry (user name, date/time, User-Agent, location, and GPS coordinates).
- **Mobile Users** sign in, receive a personalized greeting by their real name, automatically transmit their live GPS coordinates and location to the remote server, view the latest news advisories, download hazard markers onto an interactive OpenStreetMap view, and crowdsource new hazard reports directly from the field.

---

## 2. Target Users
1. **Daily Commuters & University Students (e.g., UiTM Shah Alam & Klang Valley commuters):** Need quick, glanceable warnings about road closures, flash floods, and accidents along their commute, plus an effortless way to report hazards they encounter.
2. **Safety / Operations Administrators:** Need a browser-based server console to publish verified hazard coordinates, broadcast advisories, and monitor active user telemetry logs.

---

## 3. Relation to Mobile User Characteristics
- **On-the-Move / Divided Attention:** Mobile users often check route hazards while walking or preparing to commute. NullDirection uses color-coded map pins, concise bottom-sheet summaries (hazard type, reporter, date/time), and bottom-navigation tabs (`Home`, `Hazard Map`, `News`, `About`) so critical information is reachable within 1–2 taps.
- **Urgency & Situational Awareness:** Users are greeted by their real name immediately upon login and see their current resolved street/area name and GPS coordinates on the Home dashboard without navigating through menus.
- **Crowdsourcing & Trust:** Every map marker clearly attributes **who reported the hazard** (`Administrator` vs. named crowdsourced contributor) alongside the **date and time reported**, helping mobile users judge credibility and recency.
- **Personalization & Accountability:** Real-name authentication ties both crowdsourced hazard submissions and automated GPS check-ins to verified user identities.

---

## 4. Relation to Mobile Device Characteristics
- **Built-in GPS & Location Sensors:** NullDirection leverages Android's `ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION` permissions via `geolocator` and reverse geocoding (`geocoding`) to convert raw latitude/longitude into readable place names and automatically transmit position telemetry to the remote server.
- **Intermittent Connectivity & Variable Bandwidth:** Mobile networks fluctuate in basements, highways, and storms. Cloud Firestore provides offline caching and lightweight document synchronization, paired with OpenStreetMap raster tiles (`flutter_map`) with no heavy proprietary map SDK overhead.
- **Device Heterogeneity & Telemetry Identification:** Android devices vary widely across manufacturers and OS versions. NullDirection reads device metadata (`device_info_plus`) to construct an accurate `User-Agent` header (`NullDirection/1.0.0 (Android <ver>; <manufacturer> <model>; Flutter)`), which the server records and displays in the admin telemetry table.
- **Small Screen Form Factor & Touch Ergonomics:** Multi-screen navigation (`NavigationBar`), large touch targets, long-press map pin placement, and modal bottom sheets prevent UI clutter on compact smartphone screens.
- **Battery & Resource Efficiency:** Automatic GPS transmission runs on a controlled 30-second interval while active (with an explicit user toggle on the Home screen) rather than continuous high-drain GPS polling.
