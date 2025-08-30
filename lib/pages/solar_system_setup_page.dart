import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_solar_app/models/solar_system_config.dart';
import 'package:smart_solar_app/service/home_assistant_service.dart';
import 'package:smart_solar_app/pages/map_location_page.dart';
import 'dart:convert';


class SolarSystemSetupPage extends StatefulWidget {
  final Function(SolarSystemConfig)? onComplete;

  const SolarSystemSetupPage({Key? key, this.onComplete}) : super(key: key);

  @override
  _SolarSystemSetupPageState createState() => _SolarSystemSetupPageState();
}

class _SolarSystemSetupPageState extends State<SolarSystemSetupPage> {
  final _formKey = GlobalKey<FormState>();

  // System type
  final List<String> _systemTypes = ['On-Grid', 'Off-Grid', 'Hybrid'];
  String _selectedSystemType = 'On-Grid';

  // Panel details
  final List<String> _panelBrands = [
    'Philadelphia Solar',
    'JinkoSolar',
    'Trina Solar',
    'Canadian Solar',
    'LONGi Solar',
    'JA Solar',
    'First Solar',
    'Risen Energy',
    'SunPower',
    'Other'
  ];
  String _selectedPanelBrand = 'Philadelphia Solar';

  final Map<String, List<String>> _panelModels = {
    'Philadelphia Solar': ['Philadelphia Solar 550W (550W)', 'Philadelphia Solar 450W (450W)'],
    'JinkoSolar': ['Tiger Neo 620W (620W)', 'Tiger Pro 580W (580W)', 'Eagle 400W (400W)'],
    'Trina Solar': ['Vertex 670W (670W)', 'Vertex S 430W (430W)', 'Tallmax 450W (450W)'],
    'Canadian Solar': ['HiKu 540W (540W)', 'BiHiKu 600W (600W)', 'KuMax 520W (520W)'],
    'LONGi Solar': ['Hi-MO 5 540W (540W)', 'Hi-MO 4 450W (450W)', 'Hi-MO X 410W (410W)'],
    'JA Solar': ['JAM72S30 545W (545W)', 'JAM60S20 380W (380W)'],
    'First Solar': ['Series 6 Plus 450W (450W)', 'Series 6 420W (420W)'],
    'Risen Energy': ['RSM40-8 430W (430W)', 'RSM144-7 590W (590W)'],
    'SunPower': ['Maxeon 5 AC 425W (425W)', 'Performance 380W (380W)'],
    'Other': ['Custom Panel']
  };
  String _selectedPanelModel = 'Philadelphia Solar 550W (550W)';
  int _panelCount = 26;

  // Inverter details
  final List<String> _inverterBrands = [
    'Sungrow',
    'SMA',
    'Fronius',
    'SolarEdge',
    'Huawei',
    'Growatt',
    'Enphase',
    'ABB',
    'Delta',
    'GoodWe',
    'Other'
  ];
  String _selectedInverterBrand = 'Sungrow';

  final Map<String, List<String>> _inverterModels = {
    'Sungrow': ['SG10KTL-M (10kW)', 'SG5KTL-D (5kW)', 'SG8KTL-M (8kW)', 'SG15KTL-M (15kW)'],
    'SMA': ['Sunny Tripower 10000TL (10kW)', 'Sunny Boy 5.0 (5kW)', 'Sunny Tripower 15000TL (15kW)'],
    'Fronius': ['Primo 8.2-1 (8.2kW)', 'Symo 10.0-3-M (10kW)', 'Eco 25.0-3-S (25kW)'],
    'SolarEdge': ['SE10K (10kW)', 'SE7K (7kW)', 'SE5K (5kW)', 'SE15K (15kW)'],
    'Huawei': ['SUN2000-10KTL-M0 (10kW)', 'SUN2000-5KTL-L1 (5kW)', 'SUN2000-15KTL-M0 (15kW)'],
    'Growatt': ['MIN 10000TL-X (10kW)', 'MOD 15000TL3-X (15kW)', 'MID 5000TL3-X (5kW)'],
    'Enphase': ['IQ7+ Microinverter (295W)', 'IQ8+ Microinverter (300W)'],
    'ABB': ['UNO-DM-5.0-TL-PLUS (5kW)', 'TRIO-8.5-TL-OUTD (8.5kW)'],
    'Delta': ['M8A (8kW)', 'M10A (10kW)', 'M6A (6kW)'],
    'GoodWe': ['GW10K-DT (10kW)', 'GW5K-DT (5kW)', 'GW8K-DT (8kW)'],
    'Other': ['Custom Inverter']
  };
  String _selectedInverterModel = 'SG10KTL-M (10kW)';

  // Battery details (for Off-grid systems)
  double _batteryCapacity = 10.0;
  int _batteryCount = 4;
  String _batteryType = 'lithium_ion';
  final List<String> _batteryTypes = ['lithium_ion', 'lead_acid', 'flow_battery'];

  // Installation details
  double _tiltAngle = 17.0;
  double _azimuth = 175.0;
  Map<String, dynamic> _location = {'latitude': 0.0, 'longitude': 0.0};
  String? _locationName;
  bool _isLoadingLocation = false;
  bool _isSaving = false;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _loadSavedConfig();
    _requestLocationPermission();
  }

  Future<void> _loadSavedConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final configJson = prefs.getString('solarSystemConfig');

      if (configJson != null) {
        final config = SolarSystemConfig.fromJson(jsonDecode(configJson));

        setState(() {
          _selectedSystemType = config.systemType;
          _selectedPanelBrand = config.panelBrand;
          _selectedPanelModel = config.panelModel;
          _panelCount = config.panelCount;
          _selectedInverterBrand = config.inverterBrand;
          _selectedInverterModel = config.inverterModel;
          _tiltAngle = config.tiltAngle;
          _azimuth = config.azimuth;
          _location = config.location;

          // Load battery details if they exist
          if (config.batteryCapacity != null) {
            _batteryCapacity = config.batteryCapacity!;
          }
          if (config.batteryCount != null) {
            _batteryCount = config.batteryCount!;
          }
          if (config.batteryType != null) {
            _batteryType = config.batteryType!;
          }
        });
      }
    } catch (e) {
      print('Error loading saved config: $e');
    }
  }

  Future<void> _requestLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Location services are disabled.')),
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Location permission denied.')),
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(
            'Location permissions permanently denied. Please enable in settings.'
        )),
      );
      return;
    }

    // Get current location if we have permission
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high
      );

      setState(() {
        _location = {
          'latitude': position.latitude,
          'longitude': position.longitude,
        };
        _isLoadingLocation = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingLocation = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to get location: $e')),
      );
    }
  }

  String _getBatteryTypeDisplayName(String type) {
    switch (type) {
      case 'lithium_ion':
        return 'Lithium-ion';
      case 'lead_acid':
        return 'Lead-acid';
      case 'flow_battery':
        return 'Flow Battery';
      default:
        return type;
    }
  }

  Widget _buildBatteryDetailsSection() {
    print('Building battery details section. _selectedSystemType: $_selectedSystemType');
    print('Condition result: ${_selectedSystemType == 'Off-Grid'}');

    return _selectedSystemType == 'Off-Grid'
        ? Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('4. Battery Details (Debug: $_selectedSystemType == Off-Grid)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        SizedBox(height: 12),

        TextFormField(
          decoration: InputDecoration(
            labelText: 'Battery Capacity (kWh)',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.battery_charging_full),
            hintText: 'e.g., 10.5',
          ),
          initialValue: _batteryCapacity.toString(),
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter the battery capacity';
            }
            if (double.tryParse(value) == null || double.parse(value) <= 0) {
              return 'Please enter a valid capacity';
            }
            return null;
          },
          onChanged: (value) {
            if (value.isNotEmpty && double.tryParse(value) != null) {
              setState(() {
                _batteryCapacity = double.parse(value);
              });
            }
          },
        ),
        SizedBox(height: 16),

        TextFormField(
          decoration: InputDecoration(
            labelText: 'Number of Batteries',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.battery_std),
            hintText: 'e.g., 4',
          ),
          initialValue: _batteryCount.toString(),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter the number of batteries';
            }
            if (int.tryParse(value) == null || int.parse(value) <= 0) {
              return 'Please enter a valid number';
            }
            return null;
          },
          onChanged: (value) {
            if (value.isNotEmpty && int.tryParse(value) != null) {
              setState(() {
                _batteryCount = int.parse(value);
              });
            }
          },
        ),
        SizedBox(height: 16),

        DropdownButtonFormField<String>(
          decoration: InputDecoration(
            labelText: 'Battery Type',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.battery_saver),
          ),
          value: _batteryType,
          items: _batteryTypes.map((String type) {
            return DropdownMenuItem<String>(
              value: type,
              child: Text(_getBatteryTypeDisplayName(type)),
            );
          }).toList(),
          onChanged: (newValue) {
            setState(() {
              _batteryType = newValue!;
            });
          },
        ),
        SizedBox(height: 24),
      ],
    )
        : SizedBox.shrink(); // Return an empty SizedBox for On-Grid systems
  }

  Future<void> _saveConfiguration() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSaving = true;
        _statusMessage = 'Saving configuration...';
      });

      try {
        // Create configuration object
        final config = SolarSystemConfig(
          systemType: _selectedSystemType,
          panelBrand: _selectedPanelBrand,
          panelModel: _selectedPanelModel,
          panelCount: _panelCount,
          inverterBrand: _selectedInverterBrand,
          inverterModel: _selectedInverterModel,
          batteryCapacity: _selectedSystemType == 'Off-Grid' ? _batteryCapacity : null,
          batteryCount: _selectedSystemType == 'Off-Grid' ? _batteryCount : null,
          batteryType: _selectedSystemType == 'Off-Grid' ? _batteryType : null,
          tiltAngle: _tiltAngle,
          azimuth: _azimuth,
          location: _location,
        );

        // Save locally
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('solarSystemConfig', jsonEncode(config.toJson()));

        // Send to Home Assistant
        final success = await HomeAssistantService.sendSolarSystemConfig(config);

        setState(() {
          _isSaving = false;
          _statusMessage = success
              ? 'Configuration saved!'
              : 'Configuration saved locally, but failed to send to Home Assistant.';
        });

        // Wait briefly to show the success message
        await Future.delayed(Duration(milliseconds: 500));

        // Call the onComplete callback if provided
        if (widget.onComplete != null) {
          widget.onComplete!(config);
        }

      } catch (e) {
        setState(() {
          _isSaving = false;
          _statusMessage = 'Error: $e';
        });
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.onComplete != null ? null : AppBar(
        title: Text('Solar System Configuration'),
        actions: [
          if (_isSaving)
            Padding(
              padding: EdgeInsets.only(right: 16.0),
              child: Center(child: CircularProgressIndicator(color: Colors.white)),
            )
          else
            IconButton(
              icon: Icon(Icons.check),
              onPressed: _saveConfiguration,
              tooltip: 'Save Configuration',
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // System Type Section
                Text('1. System Type',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'System Type',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedSystemType,
                  items: _systemTypes.map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    print('System type changed to: $newValue'); // Debug output
                    print('Previous value was: $_selectedSystemType');
                    setState(() {
                      _selectedSystemType = newValue!;
                    });
                    print('After setState, _selectedSystemType is: $_selectedSystemType');
                  },
                ),

                // Debug text to show current value
                Text('Current system type: $_selectedSystemType',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
                SizedBox(height: 24),

                // Panel Details Section
                Text('2. Solar Panel Details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'Panel Brand',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedPanelBrand,
                  items: _panelBrands.map((String brand) {
                    return DropdownMenuItem<String>(
                      value: brand,
                      child: Text(brand),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      _selectedPanelBrand = newValue!;
                      _selectedPanelModel = _panelModels[newValue]![0];
                    });
                  },
                ),
                SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'Panel Model',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedPanelModel,
                  items: _panelModels[_selectedPanelBrand]!.map((String model) {
                    return DropdownMenuItem<String>(
                      value: model,
                      child: Text(model),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      _selectedPanelModel = newValue!;
                    });
                  },
                ),
                SizedBox(height: 16),

                TextFormField(
                  decoration: InputDecoration(
                    labelText: 'Number of Panels',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.grid_view),
                  ),
                  initialValue: _panelCount.toString(),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the number of panels';
                    }
                    if (int.tryParse(value) == null || int.parse(value) <= 0) {
                      return 'Please enter a valid number';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    if (value.isNotEmpty && int.tryParse(value) != null) {
                      setState(() {
                        _panelCount = int.parse(value);
                      });
                    }
                  },
                ),
                SizedBox(height: 24),

                // Inverter Details Section
                Text('3. Inverter Details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'Inverter Brand',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedInverterBrand,
                  items: _inverterBrands.map((String brand) {
                    return DropdownMenuItem<String>(
                      value: brand,
                      child: Text(brand),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      _selectedInverterBrand = newValue!;
                      _selectedInverterModel = _inverterModels[newValue]![0];
                    });
                  },
                ),
                SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    labelText: 'Inverter Model',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedInverterModel,
                  items: _inverterModels[_selectedInverterBrand]!.map((String model) {
                    return DropdownMenuItem<String>(
                      value: model,
                      child: Text(model),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    setState(() {
                      _selectedInverterModel = newValue!;
                    });
                  },
                ),
                SizedBox(height: 24),

                // Battery Details Section - Only show for Off-grid systems
                _buildBatteryDetailsSection(),

                // Installation Details Section
                Text('5. Installation Details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 12),

                TextFormField(
                  decoration: InputDecoration(
                    labelText: 'Panel Tilt Angle (degrees from horizontal)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.height),
                  ),
                  initialValue: _tiltAngle.toString(),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the tilt angle';
                    }
                    if (double.tryParse(value) == null ||
                        double.parse(value) < 0 ||
                        double.parse(value) > 90) {
                      return 'Please enter a valid angle (0-90°)';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    if (value.isNotEmpty && double.tryParse(value) != null) {
                      setState(() {
                        _tiltAngle = double.parse(value);
                      });
                    }
                  },
                ),
                SizedBox(height: 16),

                TextFormField(
                  decoration: InputDecoration(
                    labelText: 'Panel Azimuth (degrees from North)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.compass_calibration),
                  ),
                  initialValue: _azimuth.toString(),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the azimuth angle';
                    }
                    if (double.tryParse(value) == null ||
                        double.parse(value) < 0 ||
                        double.parse(value) > 360) {
                      return 'Please enter a valid angle (0-360°)';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    if (value.isNotEmpty && double.tryParse(value) != null) {
                      setState(() {
                        _azimuth = double.parse(value);
                      });
                    }
                  },
                ),
                SizedBox(height: 24),

                // Location Section
                Row(
                  children: [
                    Text('6. Location',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    Spacer(),
                    ElevatedButton.icon(
                      icon: Icon(Icons.map),
                      label: Text('Select on Map'),
                      onPressed: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => MapLocationPage(
                              initialLatitude: _location['latitude'],
                              initialLongitude: _location['longitude'],
                            ),
                          ),
                        );

                        if (result != null && result is Map) {
                          setState(() {
                            _location = {
                              'latitude': result['latitude'],
                              'longitude': result['longitude'],
                            };
                            _locationName = result['locationName'] ?? 'Selected Location';
                          });
                        }
                      },
                    ),
                  ],
                ),
                SizedBox(height: 12),

                Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_locationName != null && _locationName!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: Text(
                              _locationName!,
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        Text('Latitude: ${_location['latitude'].toStringAsFixed(6)}'),
                        SizedBox(height: 8),
                        Text('Longitude: ${_location['longitude'].toStringAsFixed(6)}'),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16),
                // Save Button
                if (widget.onComplete != null)
                // For workflow mode - simple "Continue" button that uses the callback
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Theme.of(context).primaryColor,
                      ),
                      onPressed: _isSaving ? null : () {
                        // Validate the form first
                        if (_formKey.currentState!.validate()) {
                          // Create configuration object
                          final config = SolarSystemConfig(
                            systemType: _selectedSystemType,
                            panelBrand: _selectedPanelBrand,
                            panelModel: _selectedPanelModel,
                            panelCount: _panelCount,
                            inverterBrand: _selectedInverterBrand,
                            inverterModel: _selectedInverterModel,
                            batteryCapacity: _selectedSystemType == 'Off-Grid' ? _batteryCapacity : null,
                            batteryCount: _selectedSystemType == 'Off-Grid' ? _batteryCount : null,
                            batteryType: _selectedSystemType == 'Off-Grid' ? _batteryType : null,
                            tiltAngle: _tiltAngle,
                            azimuth: _azimuth,
                            location: _location,
                          );

                          // Call the callback directly
                          widget.onComplete!(config);
                        }
                      },
                      child: Text('CONTINUE TO LOCATION',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  )
                else
                // For standalone mode - full save button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Theme.of(context).primaryColor,
                      ),
                      onPressed: _isSaving ? null : _saveConfiguration,
                      child: _isSaving
                          ? CircularProgressIndicator(color: Colors.white)
                          : Text('SAVE CONFIGURATION',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),

                // Status Message
                if (_statusMessage.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text(
                      _statusMessage,
                      style: TextStyle(
                        color: _statusMessage.contains('Error')
                            ? Colors.red
                            : Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}