import 'package:flutter/material.dart';

class ModernIcons {
  // Live Production - Modern solar panel with sun rays
  static Widget solarProduction({double size = 30, Color? color}) {
    color = color ?? Colors.orange;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.grid_view_rounded, // Modern panel grid
          size: size,
          color: color,
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Icon(
            Icons.wb_sunny,
            size: size * 0.55,
            color: color,
          ),
        ),
      ],
    );
  }

  // Next Day Estimation - Modern sun with forecast element
  static Widget forecast({double size = 30, Color? color}) {
    color = color ?? Colors.amber;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.wb_sunny_rounded, // Rounded sun icon
          size: size,
          color: color,
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Icon(
            Icons.trending_up_rounded, // Trending forecast line
            size: size * 0.5,
            color: color,
          ),
        ),
      ],
    );
  }

  // Grid Usage - Home with power icon (replacing bar chart)
  static Widget homeUsage({double size = 30, Color? color}) {
    color = color ?? Colors.teal;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.home_rounded, // Modern home icon
          size: size,
          color: color,
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Icon(
            Icons.bolt_rounded, // Power/electricity bolt
            size: size * 0.5,
            color: color,
          ),
        ),
      ],
    );
  }

  // Battery Level
  static Widget batteryLevel({double size = 30, Color? color}) {
    color = color ?? Colors.blue;
    return Icon(
      Icons.battery_charging_full_rounded, // Modern battery icon
      size: size,
      color: color,
    );
  }

  // Battery Time
  static Widget batteryTime({double size = 30, Color? color}) {
    color = color ?? Colors.purple;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.battery_5_bar_rounded, // Battery icon
          size: size,
          color: color,
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Icon(
            Icons.schedule_rounded, // Clock icon
            size: size * 0.5,
            color: color,
          ),
        ),
      ],
    );
  }

  // Tab icons
  static Widget solarGridTab({double size = 24, Color? color}) {
    return Icon(
      Icons.solar_power_rounded,
      size: size,
      color: color,
    );
  }

  static Widget devicesTab({double size = 24, Color? color}) {
    return Icon(
      Icons.devices_rounded,
      size: size,
      color: color,
    );
  }

  static Icon waterDrop({double size = 24, Color? color}) {
    return Icon(Icons.water_drop, size: size, color: color ?? Colors.blue);
  }
}