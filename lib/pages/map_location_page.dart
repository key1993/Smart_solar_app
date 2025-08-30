import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class MapLocationPage extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final Function(Map<String, dynamic>)? onComplete;

  const MapLocationPage({
    Key? key,
    this.initialLatitude,
    this.initialLongitude,
    this.onComplete,
  }) : super(key: key);

  @override
  _MapLocationPageState createState() => _MapLocationPageState();
}

class _MapLocationPageState extends State<MapLocationPage> {
  GoogleMapController? _mapController;
  LatLng _selectedLocation = LatLng(0, 0);
  Set<Marker> _markers = {};
  bool _isLoading = false;
  String _locationName = "Selected Location";

  @override
  void initState() {
    super.initState();
    _initializeLocation();
  }

  Future<void> _initializeLocation() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // If initial coordinates are provided, use them
      if (widget.initialLatitude != null && widget.initialLongitude != null) {
        _selectLocation(LatLng(widget.initialLatitude!, widget.initialLongitude!));
        await _getAddressFromLatLng(_selectedLocation);
      } else {
        // Otherwise try to get current location
        await _getCurrentLocation();
      }
    } catch (e) {
      // If all fails, use a default location
      _selectLocation(LatLng(37.7749, -122.4194)); // San Francisco as default
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not determine location: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _selectLocation(LatLng position) {
    setState(() {
      _selectedLocation = position;
      _markers = {
        Marker(
          markerId: MarkerId('selected_location'),
          position: position,
          infoWindow: InfoWindow(title: _locationName),
        ),
      };
    });
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Location services are disabled')),
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Location permissions denied')),
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Location permissions permanently denied, please enable in settings'),
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition();
      LatLng location = LatLng(position.latitude, position.longitude);

      _selectLocation(location);

      if (_mapController != null) {
        _mapController!.animateCamera(CameraUpdate.newLatLngZoom(location, 15));
      }

      await _getAddressFromLatLng(location);

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not get current location: $e')),
      );
    }
  }

  Future<void> _getAddressFromLatLng(LatLng position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        setState(() {
          _locationName = place.street?.isNotEmpty == true
              ? "${place.street}, ${place.locality}"
              : "${place.locality}, ${place.country}";

          // Update marker with new info window
          _markers = {
            Marker(
              markerId: MarkerId('selected_location'),
              position: position,
              infoWindow: InfoWindow(title: _locationName),
            ),
          };
        });
      }
    } catch (e) {
      print("Error getting address: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Select Solar System Location'),
        actions: [
          IconButton(
            icon: Icon(Icons.check),
            onPressed: () {
              Navigator.pop(context, {
                'latitude': _selectedLocation.latitude,
                'longitude': _selectedLocation.longitude,
                'locationName': _locationName,
              });
            },
            tooltip: 'Confirm Location',
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: widget.initialLatitude != null && widget.initialLongitude != null
                  ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
                  : LatLng(37.7749, -122.4194), // Default to San Francisco
              zoom: 12,
            ),
            markers: _markers,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            onMapCreated: (GoogleMapController controller) {
              _mapController = controller;
            },
            onTap: (LatLng position) {
              _selectLocation(position);
              _getAddressFromLatLng(position);
            },
          ),
          if (_isLoading)
            Center(
              child: CircularProgressIndicator(
                backgroundColor: Colors.white70,
              ),
            ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _locationName,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Latitude: ${_selectedLocation.latitude.toStringAsFixed(6)}',
                          style: TextStyle(fontSize: 14),
                        ),
                        Text(
                          'Longitude: ${_selectedLocation.longitude.toStringAsFixed(6)}',
                          style: TextStyle(fontSize: 14),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Tap anywhere on the map to select a location',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: Icon(Icons.my_location),
                  label: Text('USE MY CURRENT LOCATION'),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _getCurrentLocation,
                ),
                SizedBox(height: 8),
    ElevatedButton(
    onPressed: () {
    final locationData = {
    'latitude': _selectedLocation.latitude,
    'longitude': _selectedLocation.longitude,
    'locationName': _locationName,
    };

    // Use the callback if provided, otherwise use Navigator
    if (widget.onComplete != null) {
    widget.onComplete!(locationData);
    } else {
    Navigator.pop(context, locationData);
    }
    },
    style: ElevatedButton.styleFrom(
    padding: EdgeInsets.symmetric(vertical: 12),
    backgroundColor: Theme.of(context).colorScheme.secondary,
    ),
    child: Text('CONFIRM THIS LOCATION'),
    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}