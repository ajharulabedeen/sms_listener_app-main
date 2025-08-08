// lib/screens/dashboard/dashboard_screen.dart
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class DashboardScreen extends StatefulWidget {
  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final List<_DashboardItem> items = const [
    _DashboardItem(
      label: "Allowed Senders",
      icon: Icons.person_add_alt_1,
      route: '/senders',
      gradient: LinearGradient(
        colors: [Color(0xFF42A5F5), Color(0xFF1976D2)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    _DashboardItem(
      label: "Forward List",
      icon: Icons.phone_forwarded,
      route: '/forward_list',
      gradient: LinearGradient(
        colors: [Color(0xFF66BB6A), Color(0xFF388E3C)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    _DashboardItem(
      label: "Inbox Messages",
      icon: Icons.inbox,
      route: '/inbox',
      gradient: LinearGradient(
        colors: [Color(0xFFFFB74D), Color(0xFFF57C00)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    _DashboardItem(
      label: "Forwarded Messages Log",
      icon: Icons.history,
      route: '/forwarded_messages',
      gradient: LinearGradient(
        colors: [Color(0xFFAB47BC), Color(0xFF7B1FA2)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    _DashboardItem(
      label: "Settings",
      icon: Icons.settings,
      route: '/settings',
      gradient: LinearGradient(
        colors: [Color(0xFF78909C), Color(0xFF455A64)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // _requestPermissions(); // <-- REMOVE THIS LINE
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // You can keep this to re-check permissions if the user goes to settings
      // and comes back. However, the critical ones should be handled at splash.
      _checkAndRequestPermissionsIfNeeded();
    }
  }

  // A new method to check permissions on app resume, less intrusive than the initial one
  Future<void> _checkAndRequestPermissionsIfNeeded() async {
    final List<Permission> permissionsToCheck = [
      Permission.sms,
      Permission.contacts,
      Permission.notification,
    ];

    bool needsAction = false;
    final List<String> deniedPermissionMessages = [];

    for (Permission p in permissionsToCheck) {
      var status = await p.status;
      if (!status.isGranted) {
        needsAction = true;
        String message = "";
        if (p == Permission.sms) message = "SMS permission is crucial for receiving and forwarding messages.";
        else if (p == Permission.contacts) message = "Contacts permission helps you select recipients easily.";
        else if (p == Permission.notification) message = "Notification permission keeps you informed about message activities.";
        deniedPermissionMessages.add(message);
      }
    }

    if (needsAction) {
      _showPermissionDialog(
        "Some permissions are not granted. Full functionality may be limited:\n\n${deniedPermissionMessages.map((msg) => "• $msg").join("\n")}",
      );
    }
  }


  Future<void> _showPermissionDialog(String message) async {
    if (!mounted) return; // Check if the widget is still mounted
    if (Navigator.of(context).canPop() &&
        ModalRoute.of(context)?.isCurrent != true) {
      return; // Avoid showing multiple dialogs
    }

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text("Permissions Required"),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _checkAndRequestPermissionsIfNeeded(); // Re-check if user goes back
            },
            child: const Text("Try Again"),
          ),
          TextButton(
            onPressed: () {
              openAppSettings();
              Navigator.of(context).pop();
            },
            child: const Text("Open Settings"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("SMS Forwarder Dashboard"),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.black87,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: GridView.builder(
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.0,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.pushNamed(context, item.route),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: item.gradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: item.gradient.colors.first.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item.icon, size: 48, color: Colors.white),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          item.label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardItem {
  final String label;
  final IconData icon;
  final String route;
  final LinearGradient gradient;

  const _DashboardItem({
    required this.label,
    required this.icon,
    required this.route,
    required this.gradient,
  });
}