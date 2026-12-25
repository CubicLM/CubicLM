import 'package:flutter/material.dart';

/// Game presets for the typing race.
///
/// The basic preset is the plain analog meter (no vehicles). The other
/// three swap the vehicle AND the environment, because a car, a bike and a
/// plane do not live on the same track.
enum TypingPreset {
  meter(
    label: 'Analog Meter',
    vehicle: 'Meter only',
    blurb: 'Basic preset — a single analog meter with a clock hand that '
        'follows your live typing speed.',
    maxWpm: 140,
    unit: 'WPM',
  ),
  car(
    label: 'Car',
    vehicle: 'Car',
    blurb: 'Night highway. Four cars share four lanes and your present car '
        'pulls exhaust smoke while the engine warms up.',
    maxWpm: 140,
    unit: 'km/h',
  ),
  bike(
    label: 'Bike',
    vehicle: 'Bike',
    blurb: 'Dirt trail through the hills. Lighter machine, tighter '
        'acceleration, and the road itself is narrower.',
    maxWpm: 110,
    unit: 'km/h',
  ),
  plane(
    label: 'Plane',
    vehicle: 'Plane',
    blurb: 'Runway and open sky. Speed is scaled up and every vehicle '
        'climbs instead of rolling.',
    maxWpm: 180,
    unit: 'km/h',
  );

  final String label;
  final String vehicle;
  final String blurb;
  final double maxWpm;
  final String unit;

  const TypingPreset({
    required this.label,
    required this.vehicle,
    required this.blurb,
    required this.maxWpm,
    required this.unit,
  });

  bool get hasTrack => this != TypingPreset.meter;

  /// Display speed in the preset's own unit.
  double displaySpeed(double wpm) {
    switch (this) {
      case TypingPreset.meter:
        return wpm;
      case TypingPreset.car:
        return wpm * 1.6;
      case TypingPreset.bike:
        return wpm * 1.1;
      case TypingPreset.plane:
        return wpm * 6.0;
    }
  }

  /// 0..1 needle/vehicle position for [wpm] on this preset's scale.
  double fraction(double wpm) => (wpm / maxWpm).clamp(0.0, 1.0);

  IconData get icon {
    switch (this) {
      case TypingPreset.meter:
        return Icons.speed_rounded;
      case TypingPreset.car:
        return Icons.directions_car_filled_rounded;
      case TypingPreset.bike:
        return Icons.two_wheeler_rounded;
      case TypingPreset.plane:
        return Icons.flight_rounded;
    }
  }

  /// Short environment name shown as a tag on the race preview.
  String get sceneLabel {
    switch (this) {
      case TypingPreset.meter:
        return 'ANALOG';
      case TypingPreset.car:
        return 'NIGHT HIGHWAY';
      case TypingPreset.bike:
        return 'MOUNTAIN TRAIL';
      case TypingPreset.plane:
        return 'RUNWAY & SKY';
    }
  }

  /// Icon paired with [sceneLabel] (never rely on colour alone).
  IconData get sceneIcon {
    switch (this) {
      case TypingPreset.meter:
        return Icons.speed_rounded;
      case TypingPreset.car:
        return Icons.nights_stay_rounded;
      case TypingPreset.bike:
        return Icons.landscape_rounded;
      case TypingPreset.plane:
        return Icons.flight_takeoff_rounded;
    }
  }
}

/// One lane on the preview track.
class TrackRacer {
  final String label;
  final String shortLabel;
  final double wpm;
  final Color color;
  final bool isPresent;

  const TrackRacer({
    required this.label,
    required this.shortLabel,
    required this.wpm,
    required this.color,
    this.isPresent = false,
  });
}
