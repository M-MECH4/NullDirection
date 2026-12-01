import 'package:flutter/material.dart';

class HazardVisual {
  const HazardVisual({
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final Color color;
}

HazardVisual hazardVisualFor(String hazardType) {
  final lower = hazardType.toLowerCase();
  if (lower.contains('flood')) {
    return const HazardVisual(
      icon: Icons.water_drop_rounded,
      color: Color(0xFF0284C7),
    );
  }
  if (lower.contains('closure')) {
    return const HazardVisual(
      icon: Icons.do_not_disturb_on_rounded,
      color: Color(0xFFDC2626),
    );
  }
  if (lower.contains('landslide')) {
    return const HazardVisual(
      icon: Icons.landslide_rounded,
      color: Color(0xFFB45309),
    );
  }
  if (lower.contains('accident')) {
    return const HazardVisual(
      icon: Icons.car_crash_rounded,
      color: Color(0xFFE11D48),
    );
  }
  if (lower.contains('tree')) {
    return const HazardVisual(
      icon: Icons.park_rounded,
      color: Color(0xFF15803D),
    );
  }
  if (lower.contains('damage') || lower.contains('pothole')) {
    return const HazardVisual(
      icon: Icons.construction_rounded,
      color: Color(0xFFD97706),
    );
  }
  if (lower.contains('utility') || lower.contains('power')) {
    return const HazardVisual(
      icon: Icons.bolt_rounded,
      color: Color(0xFF7C3AED),
    );
  }
  return const HazardVisual(
    icon: Icons.warning_amber_rounded,
    color: Color(0xFFEA580C),
  );
}
