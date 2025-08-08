import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:another_telephony/telephony.dart'; // Import for SMS permission
import '../dashboard/dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Ensure all necessary Flutter bindings are initialized
    WidgetsFlutterBinding.ensureInitialized();

    // Request permissions
    await _requestPermissions();

    // After permissions, navigate to the dashboard
    if (mounted) { // Check if the widget is still in the tree
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => DashboardScreen()),
      );
    }
  }

  Future<void> _requestPermissions() async {
    // List of essential permissions for your app
    final List<Permission> permissionsToRequest = [
      Permission.sms, // Crucial for telephony package
      Permission.contacts, // If you're accessing contacts
      Permission.notification, // For foreground/background notifications
    ];

    Map<Permission, PermissionStatus> statuses = {};
    try {
      statuses = await permissionsToRequest.request();
    } catch (e) {
      debugPrint("Error requesting permissions: $e");
      // Handle potential errors during permission request
    }


    bool allGranted = true;
    final List<String> deniedPermissionMessages = [];

    if (!(statuses[Permission.sms]?.isGranted ?? false)) {
      allGranted = false;
      deniedPermissionMessages.add(
        "SMS permission is crucial for receiving and forwarding messages. Please grant it.",
      );
    }
    if (!(statuses[Permission.contacts]?.isGranted ?? false)) {
      deniedPermissionMessages.add(
        "Contacts permission helps you select recipients easily.",
      );
    }
    if (!(statuses[Permission.notification]?.isGranted ?? false)) {
      deniedPermissionMessages.add(
        "Notification permission keeps you informed about message activities.",
      );
    }

    if (!allGranted) {
      // If essential permissions are not granted, show a dialog and potentially
      // open settings. You might want to make this more robust (e.g., allow retry).
      await _showPermissionDialog(
        "To ensure full functionality, especially SMS forwarding, please grant the following permissions:\n\n${deniedPermissionMessages.map((msg) => "• $msg").join("\n")}",
      );
      // After showing dialog, you might want to re-check or exit if permissions are still denied.
      // For simplicity, we'll just continue, but a real app might force permissions.
      await _requestPermissions(); // Re-request after dialog, or consider exiting
    }
  }

  Future<void> _showPermissionDialog(String message) async {
    // Ensure dialog is shown only once and correctly handles context
    if (!mounted) return; // Don't show dialog if widget is no longer in tree
    if (Navigator.of(context).canPop() && ModalRoute.of(context)?.isCurrent != true) {
      // Avoid showing multiple dialogs or dialog on top of another screen
      return;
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
              // You might want to re-try permission request or explain why it's needed again
            },
            child: const Text("Continue"), // Or "Try Again"
          ),
          TextButton(
            onPressed: () {
              openAppSettings(); // Direct user to app settings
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
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset("assets/logo/logo.png", width: 100, height: 100),
            SizedBox(height: 20),
            Text(
              "SMS Forwarder",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 30),
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text("Requesting permissions...", style: TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}