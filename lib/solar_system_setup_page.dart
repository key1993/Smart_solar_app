import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle; // For loading JSON from assets
import 'dart:convert'; // For jsonDecode
import 'package:shared_preferences/shared_preferences.dart';
// import 'dart:math'; // Not strictly needed in this file anymore

class SolarSystemSetupPage extends StatefulWidget {
  const SolarSystemSetupPage({Key? key}) : super(key: key);

  @override
  _SolarSystemSetupPageState createState() => _SolarSystemSetupPageState();
}

class _SolarSystemSetupPageState extends State<SolarSystemSetupPage> {
  String? _selectedSystemType;
  final List<String> _systemTypes = ["None", "On-Grid", "Off-Grid", "Hybrid"];
  bool _pageIsLoading = true; // Renamed to avoid conflict if you have 'isLoading' elsewhere

  // For panels
  List<dynamic> _solarPanelBrandsData = [];
  List<String> _panelBrandNames = [];
  String? _selectedPanelBrand;
  List<Map<String, dynamic>> _availablePanelModels = [];
  Map<String, dynamic>? _selectedPanelModelData;
  TextEditingController _panelCountController = TextEditingController();

  // For inverters
  List<dynamic> _allInverterData = [];
  List<String> _filteredInverterBrandNames = [];
  String? _selectedInverterBrand;
  List<Map<String, dynamic>> _availableInverterModels = [];
  Map<String, dynamic>? _selectedInverterModelData;

  TextEditingController _tiltController = TextEditingController();
  TextEditingController _azimuthController = TextEditingController();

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

  void _onSystemTypeChanged(String? newValue) {
    if (mounted) {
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
  }

  Future<void> _saveAndProceed() async {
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
          (double.tryParse(_azimuthController.text) == null || double.tryParse(_azimuthController.text)! < 0 || double.tryParse(_azimuthController.text)! > 359) ) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please enter valid tilt (0-90) and azimuth (0-359) angles.')),
        );
        return;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('solar_system_type', _selectedSystemType!);

    if (_selectedSystemType != "None") {
      await prefs.setString('selected_panel_brand', _selectedPanelBrand!);
      await prefs.setString('selected_panel_model_details', jsonEncode(_selectedPanelModelData!));
      await prefs.setString('panel_count', _panelCountController.text);

      await prefs.setString('selected_inverter_brand', _selectedInverterBrand!);
      await prefs.setString('selected_inverter_model_details', jsonEncode(_selectedInverterModelData!));

      await prefs.setString('panel_tilt_angle', _tiltController.text);
      await prefs.setString('panel_azimuth', _azimuthController.text);
    } else {
      const keysToRemove = [
        'selected_panel_brand', 'selected_panel_model_details', 'panel_count',
        'selected_inverter_brand', 'selected_inverter_model_details',
        'panel_tilt_angle', 'panel_azimuth'
      ];
      for (var key in keysToRemove) {
        await prefs.remove(key);
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Solar setup for "$_selectedSystemType" saved!')),
    );
    Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    // This 'isLoading' is from _HomeAssistantDevicePreviewPageState, not this class.
    // It should be _pageIsLoading for this class.
    if (_pageIsLoading) { // Corrected to use _pageIsLoading
      return Scaffold(
        appBar: AppBar(title: Text("Solar System Setup")),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // This is the correct build method for SolarSystemSetupPage
    return Scaffold(
      appBar: AppBar(
        title: Text("Solar System Configuration"),
      ),
      body: SingleChildScrollView(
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
                    prefixIcon: Icon(Icons.view_module) // Using a more generic icon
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

              Text("4. Installation Details", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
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
              SizedBox(height: 20),
            ],

            SizedBox(height: 30),
            ElevatedButton(
              onPressed: _saveAndProceed,
              child: Text(_selectedSystemType == "None" || _selectedSystemType == null
                  ? "Save and Continue to Dashboard"
                  : "Save Solar Setup & Continue"),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16),
                textStyle: TextStyle(fontSize: 16),
              ),
            ),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}