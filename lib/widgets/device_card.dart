import 'package:flutter/material.dart';

class DeviceCard extends StatelessWidget {
  final String name;
  final String status;
  final Widget? icon;
  final bool isActive;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const DeviceCard({
    required this.name,
    required this.status,
    this.icon,
    this.isActive = false,
    this.onTap,
    this.onLongPress,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        // Increase height to fix overflow
        height: 120, // Increase this value from previous setting
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, // Take minimum space needed
          children: [
            // Top row with icon and toggle
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.green.withOpacity(0.1)
                        : Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: icon ?? Icon(
                      Icons.device_unknown,
                      color: isActive ? Colors.green : Colors.blue,
                    ),
                  ),
                ),
                // Toggle indicator
                if (isActive != null)
                  Container(
                    width: 36,
                    height: 20,
                    decoration: BoxDecoration(
                      color: isActive ? Colors.green.withOpacity(0.8) : Colors.grey.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        margin: EdgeInsets.only(
                          left: isActive ? 12 : 4,
                          right: isActive ? 4 : 12,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 12),
            // Device name with overflow protection
            Text(
              name,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: 4),
            // Status text with overflow protection
            Text(
              status,
              style: TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}