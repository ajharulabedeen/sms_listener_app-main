import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _isServiceEnabled = false;
  bool _showSentSmsLog = true; // NEW: State for showing sent SMS log
  final Map<Permission, PermissionStatus> _permissionStatuses = {};
  bool _isLoading = true;

  final List<Permission> _requiredPermissions = [
    Permission.sms,
    Permission.notification,
    Permission.contacts,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // Observe app lifecycle
    _initializeSettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); // Stop observing
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check permissions when the app resumes (e.g., after user changes settings manually)
    if (state == AppLifecycleState.resumed) {
      _checkAllPermissions();
    }
  }

  Future<void> _initializeSettings() async {
    await _loadServiceStatus();
    await _loadShowSentSmsLogStatus(); // NEW: Load sent SMS log status
    await _checkAllPermissions();
    setState(() => _isLoading = false);
  }

  Future<void> _loadServiceStatus() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isServiceEnabled = prefs.getBool('enabled') ?? false;
    });
  }

  // NEW: Load the status for showing sent SMS log
  Future<void> _loadShowSentSmsLogStatus() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _showSentSmsLog =
          prefs.getBool('showSentSmsLog') ?? true; // Default to true
    });
  }

  Future<void> _checkAllPermissions() async {
    for (var permission in _requiredPermissions) {
      final status = await permission.status;
      _permissionStatuses[permission] = status;
    }
    // Only setState if the widget is still mounted to prevent errors after dispose
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _toggleService(bool value) async {
    if (value) {
      // When enabling, ensure all permissions are granted
      bool allPermissionsGranted = true;

      for (var permission in _requiredPermissions) {
        if (!(_permissionStatuses[permission]?.isGranted ?? false)) {
          allPermissionsGranted = false;
          final newStatus = await permission.request();
          _permissionStatuses[permission] = newStatus;

          if (!newStatus.isGranted) {
            _showPermissionExplanation(permission);
            return; // Stop if a critical permission is denied
          }
        }
      }

      if (!allPermissionsGranted) {
        // If some permissions were still not granted after request, re-check and stop.
        await _checkAllPermissions();
        return;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('enabled', value);
    setState(() => _isServiceEnabled = value);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'SMS Forwarding Service ${value ? 'enabled' : 'disabled'}.',
        ),
      ),
    );
  }

  void _showPermissionExplanation(Permission permission) {
    String title = '';
    String message = '';

    switch (permission) {
      case Permission.sms:
        title = 'SMS Permission Required';
        message =
            'To forward SMS messages, we need access to your SMS. '
            'We do not store or upload your messages.';
        break;
      case Permission.notification:
        title = 'Notification Permission';
        message =
            'We need notification permission to show you alerts when '
            'new messages are forwarded and to keep the background service running.';
        break;
      case Permission.contacts:
        title = 'Contacts Permission Required';
        message =
            'This app needs contacts permission to allow you to select recipients '
            'from your phone contacts for forwarding. We do not store or upload your contacts.';
        break;
      default:
        title = 'Permission Required';
        message =
            'This feature requires additional permissions to work properly.';
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            child: const Text('Open Settings'),
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
          ),
          TextButton(
            child: const Text('OK'),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionTile(Permission permission) {
    final status = _permissionStatuses[permission] ?? PermissionStatus.denied;
    final isGranted = status.isGranted;

    String permissionName = '';
    IconData icon;

    switch (permission) {
      case Permission.sms:
        permissionName = 'SMS Access';
        icon = Icons.sms;
        break;
      case Permission.notification:
        permissionName = 'Notifications';
        icon = Icons.notifications;
        break;
      case Permission.contacts:
        permissionName = 'Contacts Access';
        icon = Icons.contacts;
        break;
      default:
        permissionName = 'Unknown Permission';
        icon = Icons.lock;
    }

    return ListTile(
      leading: Icon(icon, color: isGranted ? Colors.green : Colors.grey),
      title: Text(permissionName),
      subtitle: Text(
        isGranted ? 'Granted' : 'Not granted',
        style: TextStyle(color: isGranted ? Colors.green : Colors.red),
      ),
      trailing: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isGranted
              ? Colors.grey
              : Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
        ),
        onPressed: () async {
          if (isGranted) return;

          final newStatus = await permission.request();
          setState(() => _permissionStatuses[permission] = newStatus);

          if (newStatus.isPermanentlyDenied) {
            _showPermissionExplanation(permission);
          }
        },
        child: Text(isGranted ? 'Granted' : 'Request'),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          CircularProgressIndicator(),
          SizedBox(height: 20),
          Text('Loading settings...'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: _buildLoadingIndicator(),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: SwitchListTile(
                title: const Text(
                  'SMS Forwarding Service',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  _isServiceEnabled
                      ? 'Service is active'
                      : 'Service is disabled',
                ),
                value: _isServiceEnabled,
                onChanged: _toggleService,
              ),
            ),

            const SizedBox(height: 24),

            Text(
              'Required Permissions',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),

            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  ..._requiredPermissions.map(_buildPermissionTile).toList(),
                ],
              ),
            ),

            const SizedBox(height: 24), // Spacer before the new button
            // NEW: Button to directly open app settings for permissions
            Center(
              // Center the button
              child: ElevatedButton.icon(
                onPressed: () {
                  openAppSettings(); // This function opens the app's settings screen
                },
                icon: const Icon(Icons.settings_applications),
                // Icon for settings
                label: const Text('Open App Permission Settings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueGrey, // A distinct color
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16), // Spacer after the button
          ],
        ),
      ),
    );
  }
}
