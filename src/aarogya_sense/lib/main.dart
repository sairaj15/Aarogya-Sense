import 'package:aarogya_sense/application.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'firebase_options.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

Future<void> requestNotificationPermissions() async {
  // iOS: Always required
  // Android: Required for Android 13+ (API 33)
  await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
    announcement: false,
    carPlay: false,
    criticalAlert: true, // for critical health alerts
    provisional: false,
  );
}

Future<void> initializeNotifications() async {
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsIOS,
  );
  await flutterLocalNotificationsPlugin.initialize(initializationSettings);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    print('DB URL = ${DefaultFirebaseOptions.currentPlatform.databaseURL}');

    await initializeNotifications();

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    runApp(const Application());
  } catch (e, stack) {
    runApp(FirebaseInitErrorApp(error: e, stack: stack));
  }
}

// Future<void> initFcmForUser(String uid) async {
//   final messaging = FirebaseMessaging.instance;

//   // Ask permission (Android 13+ / iOS).
//   await messaging.requestPermission();

//   final token = await messaging.getToken();
//   if (token != null) {
//     await FirebaseDatabase.instance.ref('users/$uid/fcmToken').set(token);
//   }

//   // Keep token updated
//   FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
//     FirebaseDatabase.instance.ref('users/$uid/fcmToken').set(newToken);
//   });
// }

class FirebaseInitErrorApp extends StatelessWidget {
  final Object error;
  final StackTrace? stack;
  const FirebaseInitErrorApp({required this.error, this.stack, super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Health App - Error',
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, color: Colors.red, size: 64),
                const SizedBox(height: 24),
                const Text(
                  'Failed to initialize app.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  error.toString(),
                  style: const TextStyle(color: Colors.redAccent, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                if (stack != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: SingleChildScrollView(
                      child: Text(
                        stack.toString(),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                        maxLines: 8,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
