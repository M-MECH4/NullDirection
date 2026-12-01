class DeveloperMember {
  const DeveloperMember({
    required this.name,
    required this.studentNumber,
    required this.role,
  });

  final String name;
  final String studentNumber;
  final String role;
}

class AppConfig {
  static const String appName = 'NullDirection';
  static const String appTagline =
      'Crowdsourced Hazard Map & Real-Time Location Telemetry';
  static const String appVersion = '1.0.0';
  static const String firebaseProjectId = 'nulldirectiondb';
  static const String firebaseDatabaseId = 'nulldirection-db';
  static const String hostingUrl = 'https://nulldirectiondb.web.app';
  static const String githubUrl = 'https://github.com/M-MECH4/NullDirection';
  static const String groupName = 'NULL';
  static const String programmeCode = 'CS266';
  static const String courseCode = 'ICT602';
  static const String copyrightStatement =
      '© 2026 Group NULL (CS266) — NullDirection. All rights reserved.';

  static const List<DeveloperMember> developers = [
    DeveloperMember(
      name: 'MUHAMAD AMSYAR IRFAN BIN MOHD AZMI',
      studentNumber: '2024206188',
      role: 'Mobile App Architecture & Telemetry',
    ),
    DeveloperMember(
      name: 'MUHAMMAD NUR AFIFI BIN SAIFUL BAHERAN',
      studentNumber: '2024243482',
      role: 'Server-Side Web Application & API',
    ),
    DeveloperMember(
      name: 'MUHAMMAD IMAN BIN HAIRUL AKMAL',
      studentNumber: '2024679988',
      role: 'Map Markers, UI/UX & Documentation',
    ),
  ];

  static const List<String> hazardTypes = [
    'Flash Flood',
    'Road Closure',
    'Landslide',
    'Traffic Accident',
    'Fallen Tree',
    'Road Damage',
    'Utility Outage',
    'Other Hazard',
  ];
}
