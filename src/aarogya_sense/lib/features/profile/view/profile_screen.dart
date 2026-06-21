import 'package:aarogya_sense/core/utils/constants.dart';
import 'package:aarogya_sense/features/authentication/service/username_service.dart';
import 'package:aarogya_sense/features/authentication/viewmodel/auth_view_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authVM = Provider.of<AuthViewModel>(context, listen: false);
    final user = authVM.user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: Text('No user logged in.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Profile Card - UPDATED
          Card(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    child: Text(
                      _getAvatarInitials(user.name), // ✅ Safe!
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name ?? 'No Name',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user.username != null && user.username!.isNotEmpty
                              ? '@${user.username}'
                              : user.email ?? 'No username',
                          style: const TextStyle(
                            color: Colors.cyanAccent,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Member since December 2025',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit),
                    tooltip: 'Edit profile',
                    onPressed: () => _showEditProfileDialog(context, authVM),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Rest of your code unchanged...
          // Card(
          //   color: Theme.of(context).cardColor,
          //   shape: RoundedRectangleBorder(
          //     borderRadius: BorderRadius.circular(16),
          //   ),
          //   child: ListTile(
          //     leading: const Icon(Icons.watch, color: Colors.cyanAccent),
          //     title: const Text('Apple Watch Series 9'),
          //     subtitle: const Text('Battery: 85% • Synced 2 min ago'),
          //     trailing: Icon(Icons.battery_full, color: Colors.green[400]),
          //   ),
          // ),
          // const SizedBox(height: 24),

          // _SettingsOption(
          //   icon: Icons.notifications,
          //   label: 'Notifications',
          //   subtitle: 'Health alerts and reminders',
          //   actionLabel: 'Configure',
          //   onTap: () {},
          // ),
          // _SettingsOption(
          //   icon: Icons.devices,
          //   label: 'Device Management',
          //   subtitle: 'Manage connected health devices',
          //   actionLabel: 'Manage',
          //   onTap: () {},
          // ),
          // _SettingsOption(
          //   icon: Icons.privacy_tip,
          //   label: 'Privacy & Data',
          //   subtitle: 'Control health data sharing',
          //   actionLabel: 'Review',
          //   onTap: () {},
          // ),
          // _SettingsOption(
          //   icon: Icons.help_outline,
          //   label: 'Help & Support',
          //   subtitle: 'Get assistance and documentation',
          //   actionLabel: 'Contact',
          //   onTap: () {},
          // ),
          // _SettingsOption(
          //   icon: Icons.tune,
          //   label: 'App Preferences',
          //   subtitle: 'Customize your experience',
          //   actionLabel: 'Edit',
          //   onTap: () {},
          // ),
          // const SizedBox(height: 32),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              await authVM.signOut();
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 24),

          Center(
            child: Text(
              'Version 2.1.0 - Build 1847',
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

// _SettingsOption unchanged...
class _SettingsOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  const _SettingsOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        leading: Icon(icon, color: Colors.cyanAccent),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white70)),
        trailing: TextButton(
          onPressed: onTap,
          child: Text(
            actionLabel,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

// ADD THIS HELPER FUNCTION
String _getAvatarInitials(String? name) {
  if (name == null || name.trim().isEmpty) return 'U';

  final words = name.trim().split(' ');
  if (words.isEmpty) return 'U';

  // Take first letter of first 2 words safely
  final initials = words.take(2).map((word) {
    return word.isNotEmpty ? word[0].toUpperCase() : '';
  }).join();

  return initials.isEmpty ? 'U' : initials;
}

// UPDATED: Edit dialog with username field
void _showEditProfileDialog(BuildContext context, AuthViewModel authVM) {
  final nameController = TextEditingController(text: authVM.user?.name ?? '');
  final usernameController = TextEditingController(
    text: authVM.user?.username ?? '',
  );
  // final deviceController = TextEditingController(
  //   text: authVM.user?.deviceId ?? '',
  // );
  bool isSaving = false;

  showDialog(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Name'),
              enabled: !isSaving,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: usernameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixText: '@',
                hintText: 'Change your shareable username',
              ),
              enabled: !isSaving,
            ),
            // const SizedBox(height: 12),
            // TextField(
            //   // controller: deviceController,
            //   decoration: const InputDecoration(labelText: 'Device ID'),
            //   enabled: !isSaving,
            // ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: isSaving
                ? null
                : () async {
                    setState(() => isSaving = true);

                    // Claim new username if changed
                    final newUsername = usernameController.text.trim();
                    if (newUsername.isNotEmpty &&
                        newUsername != authVM.user?.username) {
                      final usernameService = UsernameService();
                      if (!await usernameService.isUsernameAvailable(
                        newUsername,
                      )) {
                        setState(() => isSaving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Username already taken'),
                          ),
                        );
                        return;
                      }
                      await usernameService.claimUsername(
                        newUsername,
                        authVM.user!.uid,
                      );
                    }

                    await FirebaseFirestore.instance
                        .collection(userCollection)
                        .doc(authVM.user!.uid)
                        .update({
                          'name': nameController.text,
                          'username': newUsername.isEmpty ? null : newUsername,
                          // 'deviceId': deviceController.text,
                        });
                    await authVM.loadCurrentUser();
                    setState(() => isSaving = false);
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Profile updated')),
                    );
                  },
            child: isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
