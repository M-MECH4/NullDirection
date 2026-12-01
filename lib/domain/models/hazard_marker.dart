import 'package:cloud_firestore/cloud_firestore.dart';

class HazardMarker {
  const HazardMarker({
    required this.id,
    required this.hazardType,
    required this.locationName,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.reportedBy,
    required this.reportedByUid,
    required this.sourceRole,
    required this.reportedAt,
  });

  final String id;
  final String hazardType;
  final String locationName;
  final String description;
  final double latitude;
  final double longitude;
  final String reportedBy;
  final String reportedByUid;
  final String sourceRole;
  final DateTime reportedAt;

  bool get isAdminReport => sourceRole.toLowerCase() == 'admin';

  factory HazardMarker.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final rawTime = data['reportedAt'] ?? data['reported_at'];
    DateTime parsedTime = DateTime.now();
    if (rawTime is Timestamp) {
      parsedTime = rawTime.toDate().toLocal();
    } else if (rawTime is String) {
      parsedTime = DateTime.tryParse(rawTime)?.toLocal() ?? DateTime.now();
    }

    return HazardMarker(
      id: doc.id,
      hazardType:
          (data['hazardType'] ?? data['hazard_type'] ?? 'Hazard').toString(),
      locationName:
          (data['locationName'] ?? data['location_name'] ?? 'Unknown')
              .toString(),
      description: (data['description'] ?? '').toString(),
      latitude: (data['latitude'] as num? ?? 0).toDouble(),
      longitude: (data['longitude'] as num? ?? 0).toDouble(),
      reportedBy:
          (data['reportedBy'] ?? data['reported_by'] ?? 'Anonymous').toString(),
      reportedByUid: (data['reportedByUid'] ?? '').toString(),
      sourceRole:
          (data['sourceRole'] ?? data['source_role'] ?? 'crowd').toString(),
      reportedAt: parsedTime,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'hazardType': hazardType,
      'locationName': locationName,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'reportedBy': reportedBy,
      'reportedByUid': reportedByUid,
      'sourceRole': sourceRole,
      'reportedAt': Timestamp.fromDate(reportedAt),
    };
  }
}
