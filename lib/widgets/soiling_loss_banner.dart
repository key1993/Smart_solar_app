import 'package:flutter/material.dart';

class SoilingLossBanner extends StatelessWidget {
  final double soilingLossValue;
  final VoidCallback onTap;

  const SoilingLossBanner({
    Key? key,
    required this.soilingLossValue,
    required this.onTap,
  }) : super(key: key);

  Color _getIndicatorColor() {
    if (soilingLossValue < 0) return Colors.grey;
    if (soilingLossValue <= 7) return Colors.green;
    if (soilingLossValue <= 15) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final color = _getIndicatorColor();

    return Card(
      margin: EdgeInsets.only(bottom: 8),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left side: Icon and text
              Row(
                children: [
                  Icon(Icons.water_drop, color: color, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Panel Soiling: ',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    soilingLossValue < 0 ? 'Unknown' : '${soilingLossValue.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),

              // Right side: Three indicators
              Row(
                children: [
                  _buildIndicator(Colors.green, soilingLossValue <= 7 && soilingLossValue >= 0),
                  SizedBox(width: 8),
                  _buildIndicator(Colors.orange, soilingLossValue > 7 && soilingLossValue <= 15),
                  SizedBox(width: 8),
                  _buildIndicator(Colors.red, soilingLossValue > 15),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIndicator(Color color, bool isActive) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActive ? color : color.withOpacity(0.2),
        boxShadow: isActive ? [
          BoxShadow(
            color: color.withOpacity(0.5),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ] : null,
      ),
    );
  }
}