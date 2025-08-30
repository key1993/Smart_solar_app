import 'package:flutter/material.dart';

class SolarStatusCard extends StatelessWidget {
  final String value;
  final String label;
  final Widget icon; // Changed from IconData to Widget to support custom icons
  final VoidCallback? onTap;

  const SolarStatusCard({
    required this.value,
    required this.label,
    required this.icon,
    this.onTap,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20), // More rounded corners
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, // Left-align content
          children: [
            // Larger icon container
            Container(
              height: 60, // Bigger icon area
              width: 60,
              decoration: BoxDecoration(
                color: _getColorForLabel(label).withOpacity(0.1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Center(child: icon), // Use the icon widget
            ),
            SizedBox(height: 14),
            Text(
              value,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18), // Larger text
              textAlign: TextAlign.left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.black54),
              textAlign: TextAlign.left,
            ),
          ],
        ),
      ),
    );
  }

  // Helper method to get color based on card type
  Color _getColorForLabel(String label) {
    if (label.contains('Production')) return Colors.orange;
    if (label.contains('Next Day')) return Colors.amber;
    if (label.contains('Grid') || label.contains('Load')) return Colors.teal;
    if (label.contains('Battery')) return Colors.blue;
    return Colors.green; // Default
  }
}