import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;
  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _permissionsRequested = false;

  void _next() async {
    if (_page < 4) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.ease,
      );
    } else {
      // Request notification permissions on the last page, only once
      if (!_permissionsRequested) {
        _permissionsRequested = true;
        await _requestNotificationPermissions();
      }
      widget.onFinish();
    }
  }

  Future<void> _requestNotificationPermissions() async {
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      criticalAlert: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _OnboardingPage(
        title: "Welcome to Health App",
        description: "Your health, in your hands. Private. Powerful. Clear.",
        image: Icons.favorite,
        accent: Colors.cyanAccent,
      ),
      _OnboardingPage(
        title: "Real-Time Health Metrics",
        description: "Track your heart rate, SpO₂, steps, and more—instantly.",
        image: Icons.monitor_heart,
        accent: Colors.redAccent,
      ),
      _OnboardingPage(
        title: "Critical Alerts",
        description: "Get notified the moment something important happens.",
        image: Icons.notification_important,
        accent: Colors.amber,
      ),
      _OnboardingPage(
        title: "Family Sharing",
        description:
            "Share your health data with loved ones, or monitor theirs.",
        image: Icons.group,
        accent: Colors.greenAccent,
      ),
      _OnboardingPage(
        title: "You’re in Control",
        description: "Your data is private. You decide what to share and when.",
        image: Icons.lock,
        accent: Colors.blueGrey,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF181A20),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => pages[i],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () async {
                      if (!_permissionsRequested) {
                        _permissionsRequested = true;
                        await _requestNotificationPermissions();
                      }
                      widget.onFinish();
                    },
                    child: const Text(
                      "Skip",
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                  Row(
                    children: List.generate(
                      pages.length,
                      (i) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _page
                              ? Colors.cyanAccent
                              : Colors.white24,
                        ),
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _next,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.cyanAccent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _page == pages.length - 1 ? "Get Started" : "Next",
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  final String title, description;
  final IconData image;
  final Color accent;
  const _OnboardingPage({
    required this.title,
    required this.description,
    required this.image,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(image, size: 80, color: accent),
        const SizedBox(height: 32),
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Text(
          description,
          style: const TextStyle(fontSize: 18, color: Colors.white70),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
