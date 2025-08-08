// lib/screens/inbox/inbox_messages_screen.dart
import 'package:flutter/material.dart';
import 'package:another_telephony/telephony.dart'; // Changed from flutter_sms_inbox
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';

class MessageListScreen extends StatefulWidget {
  const MessageListScreen({super.key});

  @override
  State<MessageListScreen> createState() => _MessageListScreenState();
}

class _MessageListScreenState extends State<MessageListScreen> {
  // No longer need SmsQuery instance, as Telephony.instance handles queries directly
  List<SmsMessage> _messages = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Request SMS permission (READ_SMS is needed for querying)
      final permission = await Permission.sms.request();
      if (!permission.isGranted) {
        throw Exception("SMS permission is not granted to read inbox messages.");
      }

      // Use another_telephony to get inbox SMS messages
      final messages = await Telephony.instance.getInboxSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE], // Specify columns to retrieve
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)], // Sort by date descending
      );

      for (var msg in messages) {
        debugPrint("From: ${msg.address}\nDate: ${msg.date}\nBody: ${msg.body}\n---");
      }

      setState(() {
        _messages = messages;
      });
    } catch (e) {
      debugPrint("SMS Load Error: $e");
      setState(() {
        _errorMessage = "Failed to load messages. ${e.toString()}";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'N/A';
    final now = DateTime.now();
    // Convert timestamp (int) to DateTime if coming directly from SmsMessage.date
    final dt = DateTime.fromMillisecondsSinceEpoch(date.millisecondsSinceEpoch); // Ensure it's DateTime
    final formatter = dt.year == now.year
        ? DateFormat('dd MMM, hh:mm a')
        : DateFormat('dd MMM yyyy, hh:mm a');
    return formatter.format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('All Received SMS'),
        centerTitle: true,
        elevation: 1,
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: _loadMessages,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    } else if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 60),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.red[700]),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadMessages,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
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
    } else if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sms_failed, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              "No SMS messages found.",
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Text(
              "Pull down to refresh or check your SMS inbox.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    } else {
      return ListView.builder(
        itemCount: _messages.length,
        itemBuilder: (context, index) {
          final msg = _messages[index];
          // Use msg.address for sender and msg.date for DateTime object
          return _MessageCard(
            sender: msg.address ?? "Unknown",
            body: msg.body ?? "No content",
            date: msg.date != null ? DateTime.fromMillisecondsSinceEpoch(msg.date!) : null, // Convert int timestamp to DateTime
            formattedDate: _formatDate(msg.date != null ? DateTime.fromMillisecondsSinceEpoch(msg.date!) : null),
          );
        },
      );
    }
  }
}

class _MessageCard extends StatelessWidget {
  final String sender;
  final String body;
  final DateTime? date; // Changed to DateTime?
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
