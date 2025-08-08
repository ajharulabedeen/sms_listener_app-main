import 'package:contacts_service_plus/contacts_service_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ForwardListScreen extends StatefulWidget {
  const ForwardListScreen({super.key});

  @override
  _ForwardListScreenState createState() => _ForwardListScreenState();
}

class _ForwardListScreenState extends State<ForwardListScreen> {
  List<String> _forwardNumbers = [];
  final TextEditingController _searchController = TextEditingController();
  bool _contactsPermissionGranted = false;

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initializeScreen() async {
    await _checkAndRequestContactsPermission();
    await _loadList();
  }

  Future<void> _checkAndRequestContactsPermission() async {
    var status = await Permission.contacts.status;
    if (status.isDenied) {
      status = await Permission.contacts.request();
    }
    setState(() {
      _contactsPermissionGranted = status.isGranted;
    });

    if (!_contactsPermissionGranted && mounted) {
      _showPermissionDeniedDialog();
    }
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contacts Permission Required'),
        content: const Text(
            'To search and add numbers from your contacts, please grant contacts permission in settings.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadList() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _forwardNumbers = prefs.getStringList('forwardList') ?? [];
    });
  }

  Future<void> _addNumber(String number, {bool popOnAdd = true}) async {
    final cleanedNumber = _cleanPhoneNumber(number);
    if (cleanedNumber.isEmpty) {
      _showSnackBar('Cannot add empty number.', isError: true);
      return;
    }
    if (_forwardNumbers.contains(cleanedNumber)) {
      _showSnackBar('Number already exists in the list.', isError: true); // Added isError
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _forwardNumbers.add(cleanedNumber);
    });
    await prefs.setStringList('forwardList', _forwardNumbers);
    _showSnackBar('Number added: $cleanedNumber');
    if (popOnAdd) {
      Navigator.pop(context);
    }
    _searchController.clear();
  }

  Future<void> _removeNumber(int index) async {
    final prefs = await SharedPreferences.getInstance();
    final String removedNumber = _forwardNumbers[index];
    setState(() {
      _forwardNumbers.removeAt(index);
    });
    await prefs.setStringList('forwardList', _forwardNumbers);
    _showSnackBar('Number removed: $removedNumber');
  }

  String _cleanPhoneNumber(String number) {
    return number.replaceAll(RegExp(r'[^\d+]'), '');
  }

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

  Future<void> _searchAndAdd() async {
    final query = _searchController.text.trim();

    if (query.isEmpty) {
      _showSnackBar('Please enter a name or number to search.', isError: true);
      return;
    }

    List<Contact> contacts = [];
    if (_contactsPermissionGranted) {
      contacts = await ContactsService.getContacts(
        query: query,
        withThumbnails: true,
      );
      // Ensure contacts with no display name or phones are filtered early
      contacts = contacts.where((c) => (c.displayName != null && c.displayName!.isNotEmpty) || (c.phones != null && c.phones!.isNotEmpty)).toList();
    }

    // Sort contacts by display name
    contacts.sort((a, b) => (a.displayName ?? '').compareTo(b.displayName ?? ''));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).canvasColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10.0),
                child: Container(
                  height: 5,
                  width: 40,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
              ),
              // Option to add the raw query as a number
              ListTile(
                title: Text(
                  "Add \"$query\" as a new number",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: const Icon(Icons.add_circle_outline, color: Colors.blue),
                onTap: () {
                  _addNumber(query);
                },
              ),
              const Divider(height: 1),

              // Display contact search results
              Expanded(
                child: _contactsPermissionGranted && contacts.isNotEmpty
                    ? ListView.builder(
                  itemCount: contacts.length,
                  itemBuilder: (context, index) {
                    final c = contacts[index];
                    // Get all available phone numbers for the contact
                    final List<String> availablePhones = c.phones
                        ?.where((item) => item.value != null && item.value!.isNotEmpty)
                        .map((item) => item.value!)
                        .toList() ??
                        [];

                    if (availablePhones.isEmpty) {
                      return const SizedBox.shrink(); // Hide if no phone numbers
                    }

                    // If multiple numbers, show a sub-list or a more complex UI
                    // For simplicity, let's just show a clickable card for each number
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          child: Text(
                            c.displayName ?? 'Unnamed Contact',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                        ...availablePhones.map((phone) {
                          return ListTile(
                            leading: (c.avatar != null && c.avatar!.isNotEmpty)
                                ? CircleAvatar(backgroundImage: MemoryImage(c.avatar!))
                                : CircleAvatar(
                              backgroundColor: Theme.of(context).primaryColor,
                              child: Text(
                                c.initials(),
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            title: Text(phone),
                            subtitle: Text('Mobile' /* Or c.phones!.first.label ?? 'Phone' */), // You might want to display the label of the phone
                            trailing: IconButton(
                              icon: const Icon(Icons.person_add_alt_1, color: Colors.green),
                              onPressed: () {
                                _addNumber(phone);
                              },
                            ),
                          );
                        }).toList(),
                        if (index < contacts.length - 1)
                          const Divider(indent: 16, endIndent: 16), // Divider between contacts
                      ],
                    );
                  },
                )
                    : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _contactsPermissionGranted
                            ? Icons.person_off_outlined
                            : Icons.perm_contact_calendar,
                        size: 60,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _contactsPermissionGranted
                            ? "No contacts found matching \"$query\""
                            : "Contacts permission not granted.\nCannot search contacts.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                      ),
                      if (!_contactsPermissionGranted)
                        Padding(
                          padding: const EdgeInsets.only(top: 16.0),
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              openAppSettings();
                            },
                            icon: const Icon(Icons.settings),
                            label: const Text('Grant Permission'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("Forward Number List"),
        centerTitle: true,
        elevation: 0.5,
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Container(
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
                controller: _searchController,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  hintText: "Enter number or search contacts...",
                  prefixIcon: const Icon(Icons.phone_outlined, color: Colors.grey),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.search, color: Colors.blue), // Changed to search icon
                    onPressed: _searchAndAdd, // Now triggers the search bottom sheet
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                ),
                onSubmitted: (value) => _searchAndAdd(),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: _forwardNumbers.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.list_alt, size: 80, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text(
                      "No forwarding numbers added yet.",
                      style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Use the search bar above to add numbers.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                itemCount: _forwardNumbers.length,
                itemBuilder: (context, i) => Card(
                  margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: const CircleAvatar(
                      backgroundColor: Colors.blueAccent,
                      child: Icon(Icons.phone, color: Colors.white, size: 20),
                    ),
                    title: Text(
                      _forwardNumbers[i],
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 16,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => _removeNumber(i),
                      tooltip: 'Remove number',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}