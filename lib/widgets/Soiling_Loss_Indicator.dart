import 'package:flutter/material.dart';

class SoilingLossIndicator extends StatelessWidget {
  final double soilingLossValue;

  const SoilingLossIndicator({
    Key? key,
    required this.soilingLossValue,
  }) : super(key: key);

  Color _getIndicatorColor() {
    if (soilingLossValue < 0) return Colors.grey;
    if (soilingLossValue <= 7) return Colors.green;
    if (soilingLossValue <= 15) return Colors.orange;
    return Colors.red;
  }

  String _getStatusText() {
    if (soilingLossValue < 0) return 'Unknown';
    if (soilingLossValue <= 7) return 'Good';
    if (soilingLossValue <= 15) return 'Warning';
    return 'Critical';
  }

  @override
  Widget build(BuildContext context) {
    final color = _getIndicatorColor();
    final statusText = _getStatusText();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          soilingLossValue < 0 ? 'Unknown' : '${soilingLossValue.toStringAsFixed(1)}%',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 20),

        // Three indicators in a row
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildIndicator(Colors.green, soilingLossValue <= 7 && soilingLossValue >= 0, "Good"),
            SizedBox(width: 16),
            _buildIndicator(Colors.orange, soilingLossValue > 7 && soilingLossValue <= 15, "Warning"),
            SizedBox(width: 16),
            _buildIndicator(Colors.red, soilingLossValue > 15, "Critical"),
          ],
        ),

        SizedBox(height: 20),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            statusText,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),

        SizedBox(height: 16),
        Text(
          'Cleaning recommended: ${soilingLossValue > 7 ? 'Yes' : 'No'}',
          style: TextStyle(
            fontStyle: FontStyle.italic,
          ),
        ),

        SizedBox(height: 16),
        Text(
          'Soiling reduces efficiency by blocking sunlight from reaching the solar cells.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
      ],
    );
  }

  Widget _buildIndicator(Color color, bool isActive, String label) {
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? color : color.withOpacity(0.2),
            boxShadow: isActive ? [
              BoxShadow(
                color: color.withOpacity(0.5),
                blurRadius: 6,
                spreadRadius: 2,
              ),
            ] : null,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isActive ? color : Colors.grey,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}