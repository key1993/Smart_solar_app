import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_solar_app/models/solar_system_config.dart';
import 'package:smart_solar_app/pages/map_location_page.dart';
import 'package:smart_solar_app/service/home_assistant_service.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:smart_solar_app/pages/location_setup_page.dart';
import 'package:smart_solar_app/service/Client_Registration_Service.dart';
import 'package:smart_solar_app/main.dart'; // Import main to access HomeAssistantDevicePreviewPage
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SolarSystemWorkflowPage extends StatefulWidget {
  final int initialStep;
  const SolarSystemWorkflowPage({Key? key, this.initialStep = 0}) : super(key: key);

  @override
  _SolarSystemWorkflowPageState createState() => _SolarSystemWorkflowPageState();
}

class _SolarSystemWorkflowPageState extends State<SolarSystemWorkflowPage> {
  late int _currentStep;
  bool _isSaving = false;
  String _statusMessage = '';
  late SolarSystemConfig _config;

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep;
    _config = SolarSystemConfig(
      systemType: '',
      panelBrand: '',
      panelModel: '',
      panelCount: 0,
      inverterBrand: '',
      inverterModel: '',
      tiltAngle: 0,
      azimuth: 0,
      location: {'latitude': 0.0, 'longitude': 0.0},
    );
    _loadSavedConfig();
  }

  Future<void> _loadSavedConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final String? configJson = prefs.getString('solarSystemConfig');

    if (configJson != null) {
      try {
        final Map<String, dynamic> jsonMap = json.decode(configJson);
        setState(() {
          _config = SolarSystemConfig.fromJson(jsonMap);
        });
      } catch (e) {
        print('Error loading saved config: $e');
      }
    }
  }

  String _getTitle() {
    switch (_currentStep) {
      case 0:
        return 'Solar System Setup';
      case 1:
        return 'Select System Location';
      case 2:
        return 'Setup Complete';
      default:
        return 'Solar System Setup';
    }
  }

  void _goBack() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
    }
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return _buildSolarSystemConfigStep();
      case 1:
        return _buildLocationSelectionStep();
      case 2:
        return _buildCompletionScreen();
      default:
        return Center(child: Text('Unknown step'));
    }
  }

  Widget _buildSolarSystemConfigStep() {
    return SolarSystemConfigStep(
      initialConfig: _config,
      onComplete: (config) async {
        setState(() {
          _isSaving = true;
        });

        try {
          final prefs = await SharedPreferences.getInstance();
          _config = config;
          await prefs.setString('solarSystemConfig', jsonEncode(_config.toJson()));

          setState(() {
            _currentStep = 1; // Move to location step
            _isSaving = false;
          });
        } catch (e) {
          setState(() {
            _isSaving = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error saving configuration: $e')),
          );
        }
      },
    );
  }

  Widget _buildLocationSelectionStep() {
    final hasLocation = _config.location['latitude'] != 0 || _config.location['longitude'] != 0;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "Select Your System's Location",
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          GestureDetector(
            onTap: _openLocationMap,
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasLocation
                  ? _buildMapPreview()
                  : Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.location_on_outlined, size: 48, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'Tap to select location',
                      style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (hasLocation)
            Padding(
              padding: const EdgeInsets.only(top: 12.0),
              child: Center(
                child: Text(
                  'Location: ${_config.location['latitude'].toStringAsFixed(4)}, ${_config.location['longitude'].toStringAsFixed(4)}',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            icon: Icon(Icons.map),
            label: Text('Open Map to Select Location'),
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: _openLocationMap,
          ),
          SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Color(0xFF6750A4),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: !hasLocation
                  ? null
                  : () async {
                setState(() {
                  _isSaving = true;
                });

                try {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user == null) {
                    throw Exception("User not logged in.");
                  }

                  // *** DEBUG PRINT STARTS HERE ***
                  final configToSave = _config.toJson();
                  print("DEBUG: Saving Solar System Config to Firestore for user ${user.uid}:");
                  print(jsonEncode(configToSave)); // Pretty print the JSON
                  // *** DEBUG PRINT ENDS HERE ***

                  final userDocRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
                  await userDocRef.set({
                    'solar_system_config': configToSave,
                    'setup_flags': {
                      'solar_setup_completed': true,
                    }
                  }, SetOptions(merge: true));

                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('solar_setup_completed', true);
                  await prefs.setString('solarSystemConfig', jsonEncode(_config.toJson()));

                  await HomeAssistantService.sendSolarSystemConfig(_config);

                  if (mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const HomeAssistantDevicePreviewPage()),
                    );
                  }

                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error saving configuration: $e')),
                  );
                } finally {
                  if(mounted) {
                    setState(() {
                      _isSaving = false;
                    });
                  }
                }
              },
              child: Text(
                  'SAVE AND CONTINUE',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)
              ),
            ),
          ),
        ],
      ),
    );
  }
  void _openLocationMap() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapLocationPage(
          initialLatitude: _config.location['latitude'] ?? 0.0,
          initialLongitude: _config.location['longitude'] ?? 0.0,
        ),
      ),
    );
    if (result != null && result is Map) {
      final Map<String, dynamic> locationMap = {};
      result.forEach((key, value) {
        locationMap[key.toString()] = value;
      });
      setState(() {
        _config = SolarSystemConfig(
          systemType: _config.systemType,
          panelBrand: _config.panelBrand,
          panelModel: _config.panelModel,
          panelCount: _config.panelCount,
          inverterBrand: _config.inverterBrand,
          inverterModel: _config.inverterModel,
          tiltAngle: _config.tiltAngle,
          azimuth: _config.azimuth,
          location: locationMap,
        );
      });
    }
  }

  Widget _buildMapPreview() {
    final lat = _config.location['latitude'] ?? 0.0;
    final lng = _config.location['longitude'] ?? 0.0;
    return Stack(
      children: [
        Image.network(
          'https://maps.googleapis.com/maps/api/staticmap?center=$lat,$lng&zoom=15&size=600x400&markers=color:red%7C$lat,$lng&key=YOUR_API_KEY',
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (context, error, stackTrace) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.map, size: 48, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Map preview unavailable'),
                ],
              ),
            );
          },
        ),
        Center(
          child: Icon(Icons.location_on, color: Colors.red, size: 36),
        ),
      ],
    );
  }

  Widget _buildCompletionScreen() {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.green,
              ),
              padding: EdgeInsets.all(16),
              child: Icon(
                Icons.check,
                size: 48,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 20),
            Text(
              'Setup Complete!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Your solar system configuration has been saved and sent to Home Assistant.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 20),
            Card(
              elevation: 1,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.home_outlined, color: Colors.green, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Home Assistant Integration',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 8),
                      child: Text(
                        'Your solar system data is now available in Home Assistant with these entities:',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                    _buildEntityListItem('System Type', 'input_text.solar_system_type'),
                    _buildEntityListItem('Panel Count', 'input_text.solar_panel_count'),
                    _buildEntityListItem('Panel Power', 'input_text.solar_panel_info'),
                    _buildEntityListItem('Inverter Capacity', 'input_text.solar_inverter_info'),
                    _buildEntityListItem('Panel Tilt', 'input_text.solar_panel_tilt'),
                    _buildEntityListItem('Panel Azimuth', 'input_text.solar_panel_azimuth'),
                    _buildEntityListItem('System Latitude', 'input_text.solar_system_latitude'),
                    _buildEntityListItem('System Longitude', 'input_text.solar_system_longitude'),
                  ],
                ),
              ),
            ),
            SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  // Call the registration service
                  await ClientRegistrationService.registerClient();
                  if (!mounted) return;
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/dashboard',
                        (route) => false,
                  );
                },
                child: Text(
                  'GO TO DASHBOARD',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildEntityListItem(String name, String entityId) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle, size: 16, color: Colors.green),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name),
                Text(
                  entityId,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        automaticallyImplyLeading: _currentStep > 0,
        leading: _currentStep > 0
            ? IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: _goBack,
        )
            : null,
      ),
      body: Stack(
        children: [
          _buildCurrentStep(),
          if (_isSaving)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );
  }

// SolarSystemConfigStep remains the same as in the original file, it is not pasted here for brevity.
// (Assume the full SolarSystemConfigStep class from the original file is here)

  // Add this at the end of your "finish" or "complete" method
  Future<void> _saveSetupStatusAndContinue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('solar_setup_completed', true);

    // Navigate to the next step in the flow
    Navigator.pushReplacementNamed(context, '/location-setup');
  }
}

// Step 0: Solar System Config with Original Selection Logic
class SolarSystemConfigStep extends StatefulWidget {
  final SolarSystemConfig initialConfig;
  final Function(SolarSystemConfig) onComplete;

  const SolarSystemConfigStep({
    Key? key,
    required this.initialConfig,
    required this.onComplete,
  }) : super(key: key);

  @override
  _SolarSystemConfigStepState createState() => _SolarSystemConfigStepState();
}

class _SolarSystemConfigStepState extends State<SolarSystemConfigStep> {
  String? _selectedSystemType;
  final List<String> _systemTypes = ["None", "On-Grid", "Off-Grid", "Hybrid"];
  bool _pageIsLoading = true;
  bool _isSaving = false;
  final _formKey = GlobalKey<FormState>();

  // For panels
  List<dynamic> _solarPanelBrandsData = [];
  List<String> _panelBrandNames = [];
  String? _selectedPanelBrand;
  List<Map<String, dynamic>> _availablePanelModels = [];
  Map<String, dynamic>? _selectedPanelModelData;
  TextEditingController _panelCountController = TextEditingController();
  int _panelCount = 0;

  // For inverters
  List<dynamic> _allInverterData = [];
  List<String> _filteredInverterBrandNames = [];
  String? _selectedInverterBrand;
  List<Map<String, dynamic>> _availableInverterModels = [];
  Map<String, dynamic>? _selectedInverterModelData;

  TextEditingController _tiltController = TextEditingController();
  TextEditingController _azimuthController = TextEditingController();
  double _tiltAngle = 0.0;
  double _azimuth = 0.0;

  // Battery details (for Off-grid systems)
  double _batteryCapacity = 10.0;
  int _batteryCount = 4;
  String _batteryType = 'lithium_ion';
  final List<String> _batteryTypes = ['lithium_ion', 'lead_acid', 'flow_battery'];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await _loadDropdownData();
    await _loadSavedSolarSetup();
    if (mounted) {
      setState(() {
        _pageIsLoading = false;
      });
    }
  }

  Future<void> _loadDropdownData() async {
    try {
      final panelJsonString = await rootBundle.loadString('assets/data/solar_panels.json');
      final decodedPanelData = jsonDecode(panelJsonString) as List<dynamic>?;
      if (decodedPanelData != null && mounted) {
        setState(() {
          _solarPanelBrandsData = decodedPanelData;
          _panelBrandNames = _solarPanelBrandsData
              .map((brandData) => brandData['brand'] as String)
              .where((brandName) => brandName.isNotEmpty)
              .toList();
        });
      }

      final inverterJsonString = await rootBundle.loadString('assets/data/inverters.json');
      final decodedInverterData = jsonDecode(inverterJsonString) as List<dynamic>?;
      if (decodedInverterData != null && mounted) {
        setState(() {
          _allInverterData = decodedInverterData;
        });
      }
    } catch (e) {
      print("Error loading dropdown JSON data: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error loading component data. Please try again later.")));
      }
    }
  }

  void _filterInverterBrandsBySystemType(String? systemType) {
    if (systemType == null || systemType == "None" || _allInverterData.isEmpty) {
      if (mounted) {
        setState(() {
          _filteredInverterBrandNames = [];
          _selectedInverterBrand = null;
          _availableInverterModels = [];
          _selectedInverterModelData = null;
        });
      }
      return;
    }

    String typeFilter = "";
    if (systemType == "On-Grid") typeFilter = "on_grid";
    else if (systemType == "Off-Grid") typeFilter = "off_grid";
    else if (systemType == "Hybrid") typeFilter = "hybrid";
    else {
      if (mounted) {
        setState(() {
          _filteredInverterBrandNames = [];
        });
      }
      return;
    }

    Set<String> brandSet = {};
    for (var inverter in _allInverterData) {
      if (inverter is Map<String, dynamic> && inverter['type'] == typeFilter) {
        if (inverter['brand'] != null) {
          brandSet.add(inverter['brand'] as String);
        }
      }
    }

    if (mounted) {
      setState(() {
        _filteredInverterBrandNames = brandSet.toList()..sort();
        if (_selectedInverterBrand != null && !_filteredInverterBrandNames.contains(_selectedInverterBrand)) {
          _selectedInverterBrand = null;
          _availableInverterModels = [];
          _selectedInverterModelData = null;
        } else if (_selectedInverterBrand != null) {
          _onInverterBrandChanged(_selectedInverterBrand, loadModel: false);
        }
      });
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

  void _onSystemTypeChanged(String? newValue) {
    if (mounted) {
      print("DEBUG: System type changed to: '$newValue'");
      setState(() {
        _selectedSystemType = newValue;
        if (newValue == "None") {
          _selectedPanelBrand = null;
          _selectedPanelModelData = null;
          _availablePanelModels = [];
          _panelCountController.clear();

          _selectedInverterBrand = null;
          _selectedInverterModelData = null;
          _availableInverterModels = [];
          _filteredInverterBrandNames = [];

          _tiltController.clear();
          _azimuthController.clear();
        } else {
          _filterInverterBrandsBySystemType(newValue);
        }
      });
      print("DEBUG: After setState, _selectedSystemType is: '$_selectedSystemType'");
      print("DEBUG: Battery details should show: ${_selectedSystemType == 'Off-Grid'}");
    }
  }

  void _onPanelBrandChanged(String? brandName, {bool loadModel = true}) {
    if (brandName == null) {
      if (mounted) {
        setState(() {
          _selectedPanelBrand = null;
          _availablePanelModels = [];
          _selectedPanelModelData = null;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _selectedPanelBrand = brandName;
        if (loadModel) {
          _selectedPanelModelData = null;
        }
        final brandData = _solarPanelBrandsData.firstWhere(
                (b) => b['brand'] == brandName,
            orElse: () => null);

        if (brandData != null && brandData['models'] is List) {
          _availablePanelModels = List<Map<String, dynamic>>.from(
              (brandData['models'] as List).map((model) => model as Map<String, dynamic>)
          );
        } else {
          _availablePanelModels = [];
        }
      });
    }
  }

  void _onInverterBrandChanged(String? brandName, {bool loadModel = true}) {
    if (brandName == null || _selectedSystemType == null || _selectedSystemType == "None") {
      if (mounted) {
        setState(() {
          _selectedInverterBrand = brandName;
          _availableInverterModels = [];
          _selectedInverterModelData = null;
        });
      }
      return;
    }

    String typeFilter = "";
    if (_selectedSystemType == "On-Grid") typeFilter = "on_grid";
    else if (_selectedSystemType == "Off-Grid") typeFilter = "off_grid";
    else if (_selectedSystemType == "Hybrid") typeFilter = "hybrid";

    List<Map<String, dynamic>> modelsForBrandAndType = [];
    for (var inverter in _allInverterData) {
      if (inverter is Map<String, dynamic> &&
          inverter['brand'] == brandName &&
          inverter['type'] == typeFilter) {
        modelsForBrandAndType.add(inverter);
      }
    }

    if (mounted) {
      setState(() {
        _selectedInverterBrand = brandName;
        if (loadModel) {
          _selectedInverterModelData = null;
        }
        _availableInverterModels = modelsForBrandAndType;

        if (_selectedInverterModelData != null) {
          bool currentModelIsValid = _availableInverterModels.any((model) =>
          model['model'] == _selectedInverterModelData!['model'] &&
              model['capacity_kw']?.toString() == _selectedInverterModelData!['capacity_kw']?.toString());
          if (!currentModelIsValid) {
            _selectedInverterModelData = null;
          }
        }
      });
    }
  }

  Future<void> _loadSavedSolarSetup() async {
    // First try to use the initialConfig from the parent widget
    if (widget.initialConfig.systemType.isNotEmpty) {
      _selectedSystemType = widget.initialConfig.systemType;
      _selectedPanelBrand = widget.initialConfig.panelBrand;
      _panelCountController.text = widget.initialConfig.panelCount.toString();
      _selectedInverterBrand = widget.initialConfig.inverterBrand;
      _tiltController.text = widget.initialConfig.tiltAngle.toString();
      _azimuthController.text = widget.initialConfig.azimuth.toString();

      // Load battery details if available
      if (widget.initialConfig.batteryCapacity != null) {
        _batteryCapacity = widget.initialConfig.batteryCapacity!;
      }
      if (widget.initialConfig.batteryCount != null) {
        _batteryCount = widget.initialConfig.batteryCount!;
      }
      if (widget.initialConfig.batteryType != null) {
        _batteryType = widget.initialConfig.batteryType!;
      }

      if (_selectedSystemType != null && _selectedSystemType != "None") {
        _filterInverterBrandsBySystemType(_selectedSystemType);
      }

      return;
    }

    // Otherwise, fallback to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    _selectedSystemType = prefs.getString('solar_system_type');
    if (_selectedSystemType != null && _selectedSystemType != "None") {
      _filterInverterBrandsBySystemType(_selectedSystemType);
    }

    _panelCountController.text = prefs.getString('panel_count') ?? "";
    _selectedPanelBrand = prefs.getString('selected_panel_brand');
    if (_selectedPanelBrand != null && _panelBrandNames.contains(_selectedPanelBrand)) {
      _onPanelBrandChanged(_selectedPanelBrand, loadModel: false);
      String? savedModelJson = prefs.getString('selected_panel_model_details');
      if (savedModelJson != null) {
        try {
          Map<String, dynamic> savedModelCriteria = jsonDecode(savedModelJson);
          Map<String, dynamic>? foundModel;
          for (var modelInList in _availablePanelModels) {
            if (modelInList['model'] == savedModelCriteria['model'] &&
                modelInList['power_watt']?.toString() == savedModelCriteria['power_watt']?.toString()) {
              foundModel = modelInList;
              break;
            }
          }
          _selectedPanelModelData = foundModel;
          if (foundModel == null && savedModelJson.isNotEmpty) {
            print("Saved panel model ('${savedModelCriteria['model']}') not found. Resetting selection.");
          }
        } catch (e) {
          print("Error decoding or finding saved panel model: $e");
          _selectedPanelModelData = null;
        }
      }
    } else {
      _selectedPanelBrand = null;
      _selectedPanelModelData = null;
      _availablePanelModels = [];
    }

    _selectedInverterBrand = prefs.getString('selected_inverter_brand');
    if (_selectedInverterBrand != null && _filteredInverterBrandNames.contains(_selectedInverterBrand)) {
      _onInverterBrandChanged(_selectedInverterBrand, loadModel: false);
      String? savedInverterModelJson = prefs.getString('selected_inverter_model_details');
      if (savedInverterModelJson != null) {
        try {
          Map<String, dynamic> savedInverterCriteria = jsonDecode(savedInverterModelJson);
          Map<String, dynamic>? foundInverterModel;
          for (var modelInList in _availableInverterModels) {
            if (modelInList['model'] == savedInverterCriteria['model'] &&
                modelInList['capacity_kw']?.toString() == savedInverterCriteria['capacity_kw']?.toString()) {
              foundInverterModel = modelInList;
              break;
            }
          }
          _selectedInverterModelData = foundInverterModel;
          if (foundInverterModel == null && savedInverterModelJson.isNotEmpty) {
            print("Saved inverter model ('${savedInverterCriteria['model']}') not found for current system type/brand. Resetting selection.");
          }
        } catch (e) {
          print("Error decoding or finding saved inverter model: $e");
          _selectedInverterModelData = null;
        }
      }
    } else {
      _selectedInverterBrand = null;
      _selectedInverterModelData = null;
      if (_selectedInverterBrand == null) _availableInverterModels = [];
    }

    _tiltController.text = prefs.getString('panel_tilt_angle') ?? "";
    _azimuthController.text = prefs.getString('panel_azimuth') ?? "";

    // Load battery details from SharedPreferences if available
    final savedBatteryCapacity = prefs.getDouble('battery_capacity');
    if (savedBatteryCapacity != null) {
      _batteryCapacity = savedBatteryCapacity;
    }
    final savedBatteryCount = prefs.getInt('battery_count');
    if (savedBatteryCount != null) {
      _batteryCount = savedBatteryCount;
    }
    final savedBatteryType = prefs.getString('battery_type');
    if (savedBatteryType != null && _batteryTypes.contains(savedBatteryType)) {
      _batteryType = savedBatteryType;
    }
  }

  void _validateAndContinue() {
    if (_selectedSystemType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please select a system type to proceed.')),
      );
      return;
    }

    if (_selectedSystemType != "None") {
      if (_selectedPanelBrand == null || _selectedPanelModelData == null || _panelCountController.text.isEmpty ||
          (int.tryParse(_panelCountController.text) ?? 0) <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please complete all solar panel details correctly.')),
        );
        return;
      }
      if (_selectedInverterBrand == null || _selectedInverterModelData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please complete all inverter details.')),
        );
        return;
      }
      if (_tiltController.text.isEmpty || _azimuthController.text.isEmpty ||
          (double.tryParse(_tiltController.text) == null || double.tryParse(_tiltController.text)! < 0 || double.tryParse(_tiltController.text)! > 90) ||
          (double.tryParse(_azimuthController.text) == null || double.tryParse(_azimuthController.text)! < 0 || double.tryParse(_azimuthController.text)! > 359)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please enter valid tilt (0-90) and azimuth (0-359) angles.')),
        );
        return;
      }
    }

    // Parse values for the config object
    _panelCount = int.tryParse(_panelCountController.text) ?? 0;
    _tiltAngle = double.tryParse(_tiltController.text) ?? 0.0;
    _azimuth = double.tryParse(_azimuthController.text) ?? 0.0;

    // Create configuration object
    final config = SolarSystemConfig(
      systemType: _selectedSystemType ?? "None",
      panelBrand: _selectedPanelBrand ?? "",
      panelModel: _selectedPanelModelData != null ? _selectedPanelModelData!['model'] : "",
      panelCount: _panelCount,
      inverterBrand: _selectedInverterBrand ?? "",
      inverterModel: _selectedInverterModelData != null ? _selectedInverterModelData!['model'] : "",
      batteryCapacity: _selectedSystemType == 'Off-Grid' ? _batteryCapacity : null,
      batteryCount: _selectedSystemType == 'Off-Grid' ? _batteryCount : null,
      batteryType: _selectedSystemType == 'Off-Grid' ? _batteryType : null,
      tiltAngle: _tiltAngle,
      azimuth: _azimuth,
      location: widget.initialConfig.location,
    );

    // Save in original format as well
    _saveLegacyFormat().then((_) {
      widget.onComplete(config);
    });
  }

  Future<void> _saveLegacyFormat() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('solar_system_type', _selectedSystemType!);

    if (_selectedSystemType != "None") {
      await prefs.setString('selected_panel_brand', _selectedPanelBrand!);
      if (_selectedPanelModelData != null) {
        await prefs.setString('selected_panel_model_details', jsonEncode(_selectedPanelModelData!));
      }
      await prefs.setString('panel_count', _panelCountController.text);

      await prefs.setString('selected_inverter_brand', _selectedInverterBrand!);
      if (_selectedInverterModelData != null) {
        await prefs.setString('selected_inverter_model_details', jsonEncode(_selectedInverterModelData!));
      }

      await prefs.setString('panel_tilt_angle', _tiltController.text);
      await prefs.setString('panel_azimuth', _azimuthController.text);

      // Save battery details if Off-Grid system
      if (_selectedSystemType == 'Off-Grid') {
        await prefs.setDouble('battery_capacity', _batteryCapacity);
        await prefs.setInt('battery_count', _batteryCount);
        await prefs.setString('battery_type', _batteryType);
      }
    } else {
      const keysToRemove = [
        'selected_panel_brand', 'selected_panel_model_details', 'panel_count',
        'selected_inverter_brand', 'selected_inverter_model_details',
        'panel_tilt_angle', 'panel_azimuth', 'battery_capacity', 'battery_count', 'battery_type'
      ];
      for (var key in keysToRemove) {
        await prefs.remove(key);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_pageIsLoading) {
      return Center(child: CircularProgressIndicator());
    }

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Tell us about your solar energy system:",
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 24),

            // 1. System Type
            DropdownButtonFormField<String>(
              value: _selectedSystemType,
              hint: Text("Select System Type"),
              items: _systemTypes.map((String type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Text(type),
                );
              }).toList(),
              onChanged: _onSystemTypeChanged,
              decoration: InputDecoration(
                labelText: "1. Solar System Type",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.0),
                ),
                prefixIcon: Icon(Icons.solar_power_outlined),
              ),
              validator: (value) => value == null ? 'Please select a system type' : null,
            ),
            SizedBox(height: 20),

            // Conditional Section for Solar Details
            if (_selectedSystemType != null && _selectedSystemType != "None") ...[
              Divider(height: 30, thickness: 1),
              Text("2. Solar Panel Details", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedPanelBrand,
                hint: Text("Select Panel Brand"),
                isExpanded: true,
                items: _panelBrandNames.map((String brand) {
                  return DropdownMenuItem<String>(
                    value: brand,
                    child: Text(brand),
                  );
                }).toList(),
                onChanged: (value) => _onPanelBrandChanged(value),
                decoration: InputDecoration(labelText: "Panel Brand", border: OutlineInputBorder()),
                validator: (value) => value == null ? 'Please select a brand' : null,
              ),
              SizedBox(height: 12),

              if (_selectedPanelBrand != null && _availablePanelModels.isNotEmpty)
                DropdownButtonFormField<Map<String, dynamic>>(
                  value: _selectedPanelModelData,
                  isExpanded: true,
                  hint: Text("Select Panel Model"),
                  items: _availablePanelModels.map((model) {
                    String modelName = model['model']?.toString() ?? 'N/A';
                    String powerWatt = model['power_watt']?.toString() ?? 'N/A';
                    return DropdownMenuItem<Map<String, dynamic>>(
                      value: model,
                      child: Text("$modelName (${powerWatt}W)"),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedPanelModelData = value),
                  decoration: InputDecoration(labelText: "Panel Model", border: OutlineInputBorder()),
                  validator: (value) => value == null ? 'Please select a model' : null,
                ),
              SizedBox(height: 12),
              TextFormField(
                controller: _panelCountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: "Number of Panels",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.view_module)
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter panel count';
                  if (int.tryParse(value) == null || int.parse(value) <= 0) return 'Enter a valid number';
                  return null;
                },
              ),
              SizedBox(height: 20),
              Divider(height: 30, thickness: 1),

              Text("3. Inverter Details", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _selectedInverterBrand,
                hint: Text("Select Inverter Brand"),
                isExpanded: true,
                items: _filteredInverterBrandNames.map((String brand) {
                  return DropdownMenuItem<String>(
                    value: brand,
                    child: Text(brand),
                  );
                }).toList(),
                onChanged: (value) => _onInverterBrandChanged(value),
                decoration: InputDecoration(labelText: "Inverter Brand", border: OutlineInputBorder()),
                validator: (value) => _filteredInverterBrandNames.isEmpty ? null : (value == null ? 'Select brand' : null),
              ),
              SizedBox(height: 12),

              if (_selectedInverterBrand != null && _availableInverterModels.isNotEmpty)
                DropdownButtonFormField<Map<String, dynamic>>(
                  value: _selectedInverterModelData,
                  isExpanded: true,
                  hint: Text("Select Inverter Model"),
                  items: _availableInverterModels.map((model) {
                    String modelName = model['model']?.toString() ?? 'N/A';
                    String capacityKw = model['capacity_kw']?.toString() ?? 'N/A';
                    return DropdownMenuItem<Map<String, dynamic>>(
                      value: model,
                      child: Text("$modelName (${capacityKw}kW)"),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _selectedInverterModelData = value),
                  decoration: InputDecoration(labelText: "Inverter Model", border: OutlineInputBorder()),
                  validator: (value) => value == null ? 'Please select an inverter model' : null,
                ),
              SizedBox(height: 20),

              // Battery Details Section - Only show for Off-grid systems
              if (_selectedSystemType == 'Off-Grid') ...[
                Text("4. Battery Details", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                SizedBox(height: 16),

                TextFormField(
                  initialValue: _batteryCapacity.toString(),
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: "Battery Capacity (kWh)",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.battery_charging_full),
                    hintText: "e.g., 10.5",
                  ),
                  onChanged: (value) {
                    if (value.isNotEmpty && double.tryParse(value) != null) {
                      setState(() {
                        _batteryCapacity = double.parse(value);
                      });
                    }
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the battery capacity';
                    }
                    if (double.tryParse(value) == null || double.parse(value) <= 0) {
                      return 'Please enter a valid capacity';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 12),

                TextFormField(
                  initialValue: _batteryCount.toString(),
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: "Number of Batteries",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.battery_std),
                    hintText: "e.g., 4",
                  ),
                  onChanged: (value) {
                    if (value.isNotEmpty && int.tryParse(value) != null) {
                      setState(() {
                        _batteryCount = int.parse(value);
                      });
                    }
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter the number of batteries';
                    }
                    if (int.tryParse(value) == null || int.parse(value) <= 0) {
                      return 'Please enter a valid number';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  value: _batteryType,
                  decoration: InputDecoration(
                    labelText: "Battery Type",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.battery_saver),
                  ),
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
                SizedBox(height: 20),
              ],

              Text("5. Installation Details", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              SizedBox(height: 16),

              TextFormField(
                controller: _tiltController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: "Panel Tilt Angle (degrees from horizontal)",
                    hintText: "e.g., 30",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.architecture_outlined)
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter tilt angle';
                  final angle = double.tryParse(value);
                  if (angle == null || angle < 0 || angle > 90) return 'Enter angle between 0-90';
                  return null;
                },
              ),
              SizedBox(height: 12),

              TextFormField(
                controller: _azimuthController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: "Panel Azimuth (degrees from North)",
                    hintText: "e.g., 180 for South",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.explore_outlined)
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter azimuth';
                  final angle = double.tryParse(value);
                  if (angle == null || angle < 0 || angle > 359) return 'Enter angle between 0-359';
                  return null;
                },
              ),
            ],

            SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Theme.of(context).primaryColor,
                ),
                onPressed: _isSaving ? null : _validateAndContinue,
                child: _isSaving
                    ? CircularProgressIndicator(color: Colors.white)
                    : Text('CONTINUE TO LOCATION',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}