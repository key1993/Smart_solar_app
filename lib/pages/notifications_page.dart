// lib/pages/notifications_page.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
// Import your AppNotification model
import 'package:smart_solar_app/models/app_notification.dart'; // Adjust path if needed

class NotificationsPage extends StatefulWidget {
  final List<AppNotification> notifications;
  // Callbacks to notify the parent (_DashboardScreenState) of changes
  final Function(String notificationId) onMarkAsRead;
  final Function() onClearAllRead;
  final Function() onMarkAllAsRead;

  const NotificationsPage({
    Key? key,
    required this.notifications,
    required this.onMarkAsRead,
    required this.onClearAllRead,
    required this.onMarkAllAsRead,
  }) : super(key: key);

  @override
  _NotificationsPageState createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  // Use a local list based on the widget's list to manage state changes instantly
  late List<AppNotification> _currentNotifications;
  String _selectedFilter = "All";

  @override
  void initState() {
    super.initState();
    // Initialize the local list with the notifications passed from the dashboard
    _currentNotifications = widget.notifications;
  }

  // A getter that filters the notifications based on the selected chip
  List<AppNotification> get _filteredNotifications {
    if (_selectedFilter == "All") {
      return _currentNotifications;
    } else if (_selectedFilter == "Unread") {
      return _currentNotifications.where((n) => !n.isRead).toList();
    }
    return _currentNotifications.where((n) {
      if (_selectedFilter == "Alerts" && (n.type == AppNotificationType.error || n.type == AppNotificationType.solarAlert || n.type == AppNotificationType.gridAlert)) return true;
      if (_selectedFilter == "Warnings" && n.type == AppNotificationType.warning) return true;
      if (_selectedFilter == "Info" && n.type == AppNotificationType.info) return true;
      return false;
    }).toList();
  }

  // Helper to get an icon based on the notification type
  IconData _getIconForType(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.error:
        return Icons.error_outline;
      case AppNotificationType.solarAlert:
        return Icons.solar_power_outlined;
      case AppNotificationType.gridAlert:
        return Icons.power_outlined;
      case AppNotificationType.warning:
        return Icons.warning_amber_rounded;
      case AppNotificationType.info:
        return Icons.info_outline;
      default:
        return Icons.notifications;
    }
  }

  @override
  Widget build(BuildContext context) {
    List<AppNotification> displayedNotifications = _filteredNotifications;

    return Scaffold(
      appBar: AppBar(
        title: Text("Notifications"),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'Clear Read') {
                setState(() {
                  // This updates the local UI immediately by removing read items from the local list
                  _currentNotifications.removeWhere((n) => n.isRead);
                });
                widget.onClearAllRead(); // Notify the dashboard to update its master list and save
              } else if (value == 'Mark All Read') {
                setState(() {
                  // This updates the local UI immediately by marking all as read
                  for (var notification in _currentNotifications) {
                    notification.isRead = true;
                  }
                });
                widget.onMarkAllAsRead(); // Notify the dashboard
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'Mark All Read',
                child: Text('Mark All as Read'),
              ),
              const PopupMenuItem<String>(
                value: 'Clear Read',
                child: Text('Clear Read Notifications'),
              ),
            ],
          )
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: ["All", "Unread", "Alerts", "Warnings", "Info"].map((filter) {
                return ChoiceChip(
                  label: Text(filter, style: TextStyle(fontSize: 12)),
                  selectedColor: Theme.of(context).primaryColor.withOpacity(0.8),
                  labelStyle: _selectedFilter == filter ? TextStyle(color: Colors.white, fontWeight: FontWeight.bold) : null,
                  selected: _selectedFilter == filter,
                  onSelected: (bool selected) {
                    setState(() {
                      if (selected) _selectedFilter = filter;
                    });
                  },
                );
              }).toList(),
            ),
          ),
          Divider(height: 1),
          // List of Notifications
          Expanded(
            child: displayedNotifications.isEmpty
                ? Center(child: Text("No notifications to display for '$_selectedFilter'."))
                : ListView.builder(
              itemCount: displayedNotifications.length,
              itemBuilder: (context, index) {
                final notification = displayedNotifications[index];
                return ListTile(
                  leading: Icon(
                    notification.isRead ? _getIconForType(notification.type) : Icons.notifications_active,
                    color: notification.isRead
                        ? Colors.grey
                        : (notification.type == AppNotificationType.error || notification.type == AppNotificationType.solarAlert || notification.type == AppNotificationType.gridAlert
                        ? Colors.red.shade700
                        : notification.type == AppNotificationType.warning ? Colors.orange.shade700 : Theme.of(context).primaryColor),
                  ),
                  title: Text(notification.title, style: TextStyle(fontWeight: notification.isRead ? FontWeight.normal : FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(notification.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                      SizedBox(height: 4),
                      Text(
                        DateFormat('dd MMM, hh:mm a').format(notification.timestamp),
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                  onTap: () {
                    if (!notification.isRead) {
                      // Update the local state of THIS page immediately for a live feel
                      setState(() {
                        notification.isRead = true;
                      });
                      // Then notify the parent (_DashboardScreenState) to update its master list and save
                      widget.onMarkAsRead(notification.id);
                    }

                    // TODO: You can add logic here to show a details dialog or navigate
                    // based on notification.data if available.
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}