import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SenderListScreen extends StatefulWidget {
  const SenderListScreen({super.key});

  @override
  _SenderListScreenState createState() => _SenderListScreenState();
}

class _SenderListScreenState extends State<SenderListScreen> {
  List<String> _senders = [];
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSenders();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Loads the list of allowed senders from SharedPreferences.
  Future<void> _loadSenders() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _senders = prefs.getStringList('senders') ?? [];
    });
  }

  // Adds a new sender to the list and saves it to SharedPreferences.
  Future<void> _addSender(String sender) async {
    final cleanedSender = sender.trim();
    if (cleanedSender.isEmpty) {
      _showSnackBar('Sender cannot be empty.', isError: true);
      return;
    }
    if (_senders.contains(cleanedSender)) {
      _showSnackBar('This sender is already added.', isError: true);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _senders.add(cleanedSender);
    });
    await prefs.setStringList('senders', _senders);
    _controller.clear();
    _showSnackBar('Sender "$cleanedSender" added.');
  }

  // Deletes a sender from the list and updates SharedPreferences.
  Future<void> _deleteSender(int index) async {
    final prefs = await SharedPreferences.getInstance();
    final String removedSender = _senders[index];
    setState(() {
      _senders.removeAt(index);
    });
    await prefs.setStringList('senders', _senders);
    _showSnackBar('Sender "$removedSender" removed.');
  }

  // Displays a SnackBar with a message.
  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("Allowed Senders"),
        centerTitle: true,
        elevation: 0.5,
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: TextField(
                controller: _controller,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  // UPDATED: More descriptive hint text for masking names
                  hintText: "Enter a sender name (e.g., 'HBL') or a phone number...",
                  prefixIcon: const Icon(Icons.person_outline, color: Colors.grey),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                    onPressed: () => _addSender(_controller.text),
                    tooltip: 'Add sender',
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                ),
                onSubmitted: (value) => _addSender(value),
              ),
            ),
          ),

          // ADDED: Informative text block to guide the user
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              "To forward messages from companies (like banks), enter their name "
                  "exactly as it appears as the sender in your SMS inbox.",
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: _senders.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person_add_disabled, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    "No allowed senders added yet.",
                    style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Only messages from senders in this list will be forwarded.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                  ),
                ],
              ),
            )
                : ListView.builder(
              itemCount: _senders.length,
              itemBuilder: (context, i) => Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  // The leading icon now changes based on the sender type
                  leading: CircleAvatar(
                    backgroundColor: _senders[i].startsWith('+') || int.tryParse(_senders[i]) != null
                        ? Colors.lightBlueAccent
                        : Colors.orangeAccent,
                    child: Icon(
                      _senders[i].startsWith('+') || int.tryParse(_senders[i]) != null
                          ? Icons.phone_android
                          : Icons.label_important_outline,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    _senders[i],
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _deleteSender(i),
                    tooltip: 'Remove sender',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}