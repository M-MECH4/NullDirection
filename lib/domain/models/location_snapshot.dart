class LocationSnapshot {
  const LocationSnapshot({
    required this.latitude,
    required this.longitude,
    required this.locationName,
    required this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final String locationName;
  final DateTime capturedAt;

  String get formattedCoordinates =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
}
