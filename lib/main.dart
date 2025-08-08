// lib/main.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:another_telephony/telephony.dart';

// Import your screens
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/forward/forward_list_screen.dart';
import 'screens/forward/forwarded_messages_screen.dart';
import 'screens/inbox/inbox_messages_screen.dart';
import 'screens/senders/allowed_senders_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/splash/splash_screen.dart';

final Telephony telephony = Telephony.instance;

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  telephony.listenIncomingSms(
    onNewMessage: (SmsMessage message) {
      debugPrint(
        "Foreground SMS received: ${message.address} - ${message.body}",
      );
      backgroundMessageHandler(message);
    },
    onBackgroundMessage: backgroundMessageHandler,
    listenInBackground: true,
  );

  runApp(SMSForwarderApp());
}

void showAppSnackBar(String message, {bool isError = false}) {
  if (navigatorKey.currentState?.context != null) {
    ScaffoldMessenger.of(navigatorKey.currentState!.context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(10),
      ),
    );
  }
}

class ForwardedMessage {
  final String originalSender;
  final String messageBody;
  final String forwardedTo;
  final int timestamp;
  final int? simSubscriptionId;

  ForwardedMessage({
    required this.originalSender,
    required this.messageBody,
    required this.forwardedTo,
    required this.timestamp,
    this.simSubscriptionId,
  });

  Map<String, dynamic> toJson() => {
    'originalSender': originalSender,
    'messageBody': messageBody,
    'forwardedTo': forwardedTo,
    'timestamp': timestamp,
    'simSubscriptionId': simSubscriptionId,
  };

  factory ForwardedMessage.fromJson(Map<String, dynamic> json) =>
      ForwardedMessage(
        originalSender: json['originalSender'],
        messageBody: json['messageBody'],
        forwardedTo: json['forwardedTo'],
        timestamp: json['timestamp'],
        simSubscriptionId: json['simSubscriptionId'] as int?,
      );
}

Future<void> saveForwardedMessage(ForwardedMessage msg) async {
  final prefs = await SharedPreferences.getInstance();
  final String? existing = prefs.getString('forwardedMessages');
  List<ForwardedMessage> messages = [];

  if (existing != null) {
    try {
      final List<dynamic> decoded = jsonDecode(existing);
      messages = decoded
          .map((e) => ForwardedMessage.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error parsing existing forwarded messages: $e');
      messages = [];
    }
  }

  messages.insert(
    0,
    msg,
  );

  const int maxLogSize = 100;
  if (messages.length > maxLogSize) {
    messages = messages.sublist(0, maxLogSize);
  }

  prefs.setString(
    'forwardedMessages',
    jsonEncode(messages.map((e) => e.toJson()).toList()),
  );
}

@pragma('vm:entry-point')
void backgroundMessageHandler(SmsMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final bool isEnabled =
      prefs.getBool('enabled') ?? false;
  if (!isEnabled) {
    debugPrint("Background handler: Service is disabled. Not forwarding.");
    showAppSnackBar("SMS Forwarding Service is disabled.", isError: true);
    return;
  }

  final List<String> allowedSenders =
      prefs.getStringList('senders') ?? [];
  final List<String> forwardNumbers =
      prefs.getStringList('forwardList') ?? [];

  debugPrint("Background handler: Received SMS from ${message.address}");
  debugPrint("Background handler: Allowed Senders: $allowedSenders");
  debugPrint("Background handler: Forward Numbers: $forwardNumbers");
  debugPrint(
    "Background handler: SIM Subscription ID: ${message.subscriptionId}",
  );

  bool senderMatched = allowedSenders.any(
        (allowedSender) =>
    message.address != null &&
        message.address!.toLowerCase().contains(allowedSender.toLowerCase()),
  );

  if (senderMatched && forwardNumbers.isNotEmpty) {
    debugPrint(
      "Background handler: Sender matched. Attempting to forward SMS to ${forwardNumbers.length} recipients.",
    );
    showAppSnackBar(
      "Incoming SMS from ${message.address}. Forwarding...",
      isError: false,
    );

    for (String forwardTo in forwardNumbers) {
      debugPrint(
        "Background handler: Attempting to send SMS to $forwardTo using another_telephony...",
      );
      try {
        await telephony.sendSms(
          to: forwardTo,
          message: message.body ?? 'No SMS Body',
          subscriptionId: message.subscriptionId ?? -1,
          statusListener: (status) {
            debugPrint(
              "SMS Status: ${status.name}",
            );
            if (status == SendStatus.SENT) {
              debugPrint("Azad Message SENT");
            } else if (status == SendStatus.DELIVERED) {
              debugPrint("Azad Message DELIVERED");
            }
          },
        );

        debugPrint(
          "Background handler: SMS sent to $forwardTo via another_telephony.",
        );
        showAppSnackBar("SMS sent to $forwardTo (Success)", isError: false);

        final forwardedMsg = ForwardedMessage(
          originalSender: message.address ?? 'Unknown Sender',
          messageBody: message.body ?? 'No Message Body',
          forwardedTo: forwardTo,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          simSubscriptionId: message.subscriptionId ?? -1,
        );
        await saveForwardedMessage(forwardedMsg);
        debugPrint(
          "Background handler: Logged forwarded message for $forwardTo.",
        );

        await Future.delayed(
          const Duration(seconds: 2),
        );
        debugPrint("Background handler: Delay finished for $forwardTo.");
      } catch (e) {
        debugPrint(
          "Background handler: !!! ERROR sending SMS to $forwardTo with another_telephony: $e",
        );
        showAppSnackBar(
          "Error sending SMS to $forwardTo: ${e.toString()}",
          isError: true,
        );
      }
    }
    debugPrint(
      "Background handler: Finished attempting to forward SMS to all recipients.",
    );
  } else {
    debugPrint(
      "Background handler: Sender not matched or no forward numbers. Not forwarding.",
    );
    showAppSnackBar(
      "SMS not forwarded: Sender not matched or no recipients.",
      isError: true,
    );
  }
}

class SMSForwarderApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SMS Forwarder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue),
      navigatorKey: navigatorKey,
      initialRoute: '/',
      routes: {
        '/': (_) => SplashScreen(),
        '/dashboard': (_) => DashboardScreen(),
        '/senders': (_) => SenderListScreen(),
        '/inbox': (_) => MessageListScreen(),
        '/settings': (_) => SettingsScreen(),
        '/forward_list': (_) => ForwardListScreen(),
        '/forwarded_messages': (_) => ForwardedMessagesScreen(),
      },
    );
  }
}