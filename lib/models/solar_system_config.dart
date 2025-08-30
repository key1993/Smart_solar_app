class SolarSystemConfig {
  final String systemType;
  final String panelBrand;
  final String panelModel;
  final int panelCount;
  final String inverterBrand;
  final String inverterModel;
  final double? batteryCapacity;
  final int? batteryCount;
  final String? batteryType;
  final double tiltAngle;
  final double azimuth;
  final Map<String, dynamic> location;

  SolarSystemConfig({
    required this.systemType,
    required this.panelBrand,
    required this.panelModel,
    required this.panelCount,
    required this.inverterBrand,
    required this.inverterModel,
    this.batteryCapacity,
    this.batteryCount,
    this.batteryType,
    required this.tiltAngle,
    required this.azimuth,
    required this.location,
  });

  Map<String, dynamic> toJson() {
    return {
      'system_type': systemType,
      'panel_brand': panelBrand,
      'panel_model': panelModel,
      'panel_count': panelCount,
      'inverter_brand': inverterBrand,
      'inverter_model': inverterModel,
      'battery_capacity': batteryCapacity,
      'battery_count': batteryCount,
      'battery_type': batteryType,
      'tilt_angle': tiltAngle,
      'azimuth': azimuth,
      'location': location,
    };
  }

  factory SolarSystemConfig.fromJson(Map<String, dynamic> json) {
    return SolarSystemConfig(
      systemType: json['system_type'] ?? 'On-Grid',
      panelBrand: json['panel_brand'] ?? '',
      panelModel: json['panel_model'] ?? '',
      panelCount: json['panel_count'] ?? 0,
      inverterBrand: json['inverter_brand'] ?? '',
      inverterModel: json['inverter_model'] ?? '',
      batteryCapacity: json['battery_capacity']?.toDouble(),
      batteryCount: json['battery_count'],
      batteryType: json['battery_type'],
      tiltAngle: json['tilt_angle']?.toDouble() ?? 0.0,
      azimuth: json['azimuth']?.toDouble() ?? 0.0,
      location: json['location'] ?? {'latitude': 0.0, 'longitude': 0.0},
    );
  }
}