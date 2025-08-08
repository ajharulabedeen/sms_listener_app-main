import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart'; // Import for querying sent SMS
import 'package:permission_handler/permission_handler.dart'; // Required for permission handling
import '../../../main.dart'; // Assuming ForwardedMessage is defined here

class ForwardedMessagesScreen extends StatefulWidget {
  const ForwardedMessagesScreen({super.key});

  @override
  _ForwardedMessagesScreenState createState() => _ForwardedMessagesScreenState();
}

class _ForwardedMessagesScreenState extends State<ForwardedMessagesScreen> with SingleTickerProviderStateMixin {
  List<ForwardedMessage> _forwardedMessages = [];
  List<SmsMessage> _sentMessages = []; // New list for sent messages
  bool _isLoadingForwarded = true;
  bool _isLoadingSent = true; // New loading state for sent messages
  String? _errorMessageForwarded; // Error for forwarded messages
  String? _errorMessageSent; // Error for sent messages

  TabController? _tabController; // Made nullable to prevent LateInitializationError
  final SmsQuery _smsQuery = SmsQuery(); // Instance to query SMS

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this); // Initialize TabController with 2 tabs
    _tabController!.addListener(_handleTabSelection); // Listen for tab changes (using ! because it's initialized here)

    _loadForwardedMessages(); // Load forwarded messages on init
    _loadSentMessages(); // Load sent messages on init
  }

  @override
  void dispose() {
    // Only dispose if _tabController has been initialized
    _tabController?.removeListener(_handleTabSelection); // Remove listener
    _tabController?.dispose(); // Dispose TabController
    super.dispose();
  }

  void _handleTabSelection() {
    // Optional: Add logic here if you need to refresh data when tabs are switched
    // For now, data is loaded once on initState and refreshed with pull-to-refresh.
  }

  Future<void> _loadForwardedMessages() async {
    setState(() {
      _isLoadingForwarded = true;
      _errorMessageForwarded = null; // Clear any previous error
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonStr = prefs.getString('forwardedMessages');

      if (jsonStr == null || jsonStr.isEmpty) {
        setState(() {
          _forwardedMessages = [];
        });
        return; // Exit if no data
      }

      final List<dynamic> decoded = jsonDecode(jsonStr);
      setState(() {
        _forwardedMessages = decoded
            .map((e) => ForwardedMessage.fromJson(e as Map<String, dynamic>))
            .toList();
        // Sort by timestamp descending (most recent first)
        _forwardedMessages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      });
    } catch (e) {
      debugPrint('Error loading forwarded messages: $e');
      setState(() {
        _errorMessageForwarded = 'Failed to load messages. Data might be corrupted.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessageForwarded!),
            backgroundColor: Colors.redAccent,
          ),
        );
      });
    } finally {
      setState(() {
        _isLoadingForwarded = false;
      });
    }
  }

  // New method to load sent messages from the device's SMS inbox
  Future<void> _loadSentMessages() async {
    setState(() {
      _isLoadingSent = true;
      _errorMessageSent = null;
    });

    try {
      // Request SMS permission if not already granted.
      // This is crucial for accessing device SMS.
      var permissionStatus = await Permission.sms.request();
      if (!permissionStatus.isGranted) {
        throw Exception("SMS permission not granted to read sent messages.");
      }

      final messages = await _smsQuery.querySms(
        kinds: [SmsQueryKind.sent], // Query only sent messages
        sort: true, // Sort by date descending by default
      );

      setState(() {
        _sentMessages = messages;
      });
    } catch (e) {
      debugPrint("Error loading sent messages: $e");
      setState(() {
        _errorMessageSent = "Failed to load sent messages: ${e.toString()}";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessageSent!),
            backgroundColor: Colors.redAccent,
          ),
        );
      });
    } finally {
      setState(() {
        _isLoadingSent = false;
      });
    }
  }

  // Refactored date formatting for better readability and consistency
  String _formatTimestamp(int timestamp) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();

    // Show date if not today, otherwise just time
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return DateFormat('hh:mm a').format(dt); // Just time for today
    } else if (dt.year == now.year) {
      return DateFormat('dd MMM, hh:mm a').format(dt); // Date and time for current year
    } else {
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt); // Full date and time for past years
    }
  }

  // Formats DateTime object for sent messages
  String _formatDate(DateTime? date) {
    if (date == null) return 'N/A';
    final now = DateTime.now();
    final formatter = date.year == now.year
        ? DateFormat('dd MMM, hh:mm a')
        : DateFormat('dd MMM yyyy, hh:mm a');
    return formatter.format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50], // Consistent light background
      appBar: AppBar(
        title: const Text("Message Logs"), // More generic title
        centerTitle: true,
        elevation: 0.5, // Subtle shadow for AppBar
        backgroundColor: Theme.of(context).primaryColor, // Use primary color
        foregroundColor: Colors.white, // White text/icons
        bottom: TabBar( // Add TabBar to the AppBar
          controller: _tabController, // Use the now nullable controller
          tabs: const [
            Tab(text: "FORWARDED LOG", icon: Icon(Icons.history)),
            Tab(text: "SENT SMS", icon: Icon(Icons.send_outlined)),
          ],
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
        ),
      ),
      body: TabBarView( // Use TabBarView to switch content based on tab
        controller: _tabController, // Use the now nullable controller
        children: [
          RefreshIndicator( // Pull-to-refresh for Forwarded Log
            onRefresh: _loadForwardedMessages,
            child: _buildForwardedMessagesBody(),
          ),
          RefreshIndicator( // Pull-to-refresh for Sent SMS Log
            onRefresh: _loadSentMessages,
            child: _buildSentMessagesBody(),
          ),
        ],
      ),
    );
  }

  // Builds the body content for the Forwarded Messages Log tab
  Widget _buildForwardedMessagesBody() {
    if (_isLoadingForwarded) {
      return const Center(child: CircularProgressIndicator());
    } else if (_errorMessageForwarded != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 60),
              const SizedBox(height: 16),
              Text(
                _errorMessageForwarded!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.red[700]),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadForwardedMessages,
                icon: const Icon(Icons.refresh),
                label: const Text('Tap to Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (_forwardedMessages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.message_outlined, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              "No forwarded messages found yet.",
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              "Messages will appear here once they are forwarded.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    } else {
      return ListView.builder(
        itemCount: _forwardedMessages.length,
        itemBuilder: (context, i) {
          final msg = _forwardedMessages[i];
          return _ForwardedMessageCard(
            message: msg,
            formatTimestamp: _formatTimestamp,
          );
        },
      );
    }
  }

  // Builds the body content for the Sent Messages Log tab
  Widget _buildSentMessagesBody() {
    if (_isLoadingSent) {
      return const Center(child: CircularProgressIndicator());
    } else if (_errorMessageSent != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 60),
              const SizedBox(height: 16),
              Text(
                _errorMessageSent!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.red[700]),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadSentMessages,
                icon: const Icon(Icons.refresh),
                label: const Text('Tap to Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (_sentMessages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sms_failed, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              "No sent SMS messages found on this device.",
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              "Ensure SMS permission is granted and pull down to refresh.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    } else {
      return ListView.builder(
        itemCount: _sentMessages.length,
        itemBuilder: (context, i) {
          final msg = _sentMessages[i];
          return _MessageCard( // Reusing the _MessageCard from InboxMessagesScreen
            sender: msg.address ?? "Unknown Recipient", // For sent messages, 'address' is the recipient
            body: msg.body ?? "No content",
            date: msg.date,
            formattedDate: _formatDate(msg.date),
          );
        },
      );
    }
  }
}

// Extracted the message card into a separate StatelessWidget
class _ForwardedMessageCard extends StatelessWidget {
  final ForwardedMessage message;
  final String Function(int) formatTimestamp;

  const _ForwardedMessageCard({
    required this.message,
    required this.formatTimestamp,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), // Increased margins
      elevation: 3, // Slightly more prominent card
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15), // More rounded corners
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0), // Increased padding inside card
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    "From: ${message.originalSender}",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.blueAccent, // Highlight original sender
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 18,
                  color: Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "To: ${message.forwardedTo}",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.green, // Highlight forwarded recipient
                    ),
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const Divider(height: 20, thickness: 0.8), // Separator
            Text(
              message.messageBody,
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[800],
                height: 1.4, // Improved line height
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                formatTimestamp(message.timestamp),
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Reusing _MessageCard from InboxMessagesScreen for displaying sent messages
// This class should ideally be in a common widgets file or defined in InboxMessagesScreen itself
// and then imported. For this context, I'm including it here for completeness.
class _MessageCard extends StatelessWidget {
  final String sender; // For sent messages, this is the recipient
  final String body;
  final DateTime? date;
  final String formattedDate;

  const _MessageCard({
    required this.sender,
    required this.body,
    required this.date,
    required this.formattedDate,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sender,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              body,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                formattedDate,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
