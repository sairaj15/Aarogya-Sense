import 'package:aarogya_sense/core/shimmer/family_screen_shimmer.dart';
import 'package:aarogya_sense/features/authentication/viewmodel/auth_view_model.dart';
import 'package:aarogya_sense/features/health_dashboard/viewmodel/health_data_view_model.dart';
import 'package:aarogya_sense/features/sharing/viewmodel/sharing_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authVM = Provider.of<AuthViewModel>(context, listen: false);
    final myUid = authVM.user?.uid ?? '';

    return ChangeNotifierProvider(
      create: (_) => SharingViewModel()..fetchSharingLists(myUid),
      child: Scaffold(
        appBar: AppBar(title: const Text('Family Sharing')),
        body: Consumer<SharingViewModel>(
          builder: (context, vm, _) {
            if (vm.isLoading) {
              return const FamilyShimmer();
            }
            if (vm.error != null) {
              return Center(
                child: Text(
                  vm.error!,
                  style: const TextStyle(color: Colors.red),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  "Monitor and share health data with your family",
                  style: TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 24),
                _FamilyMemberCard(label: 'Me', userId: myUid, isMe: true),
                const SizedBox(height: 32),
                if (vm.sharedToMe.isNotEmpty) ...[
                  const Text(
                    'Shared With Me',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  ...vm.sharedToMe.map(
                    (uid) =>
                        _FamilyMemberCard(label: 'Family Member', userId: uid),
                  ),
                  const SizedBox(height: 32),
                ],
                if (vm.sharedWith.isNotEmpty) ...[
                  const Text(
                    'I Share With',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  ...vm.sharedWith.map(
                    (uid) => _FamilyMemberCard(label: 'Shared', userId: uid),
                  ),
                  const SizedBox(height: 32),
                ],
                ElevatedButton.icon(
                  onPressed: () async {
                    final vm = context.read<SharingViewModel>();
                    final authVM = context.read<AuthViewModel>();
                    final myUid = authVM.user?.uid;
                    if (myUid == null || myUid.isEmpty) return;

                    final controller = TextEditingController();

                    // CHANGED: targetInput instead of targetUid
                    final targetInput = await showDialog<String>(
                      context: context,
                      builder: (ctx) {
                        return AlertDialog(
                          title: const Text('Add Family Member'),
                          content: TextField(
                            controller: controller,
                            decoration: const InputDecoration(
                              labelText: 'Family member username',
                              hintText: 'johndoe',
                              prefixText: '@',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () {
                                final value = controller.text.trim();
                                Navigator.of(
                                  ctx,
                                ).pop(value.isEmpty ? null : value);
                              },
                              child: const Text('Add'),
                            ),
                          ],
                        );
                      },
                    );

                    // FIXED: Use targetInput (what user typed)
                    if (targetInput != null && targetInput.isNotEmpty) {
                      await vm.shareWithUser(myUid, targetInput);

                      // Show success/error after sharing completes
                      if (vm.error == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Family member added')),
                        );
                      } else {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(vm.error!)));
                      }
                    }
                  },
                  icon: const Icon(Icons.person_add),
                  label: const Text('Add Family Member'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: Colors.cyanAccent,
                    foregroundColor: Colors.black,
                    textStyle: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),

                // const SizedBox(height: 32),
                // _PrivacySettingsCard(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FamilyMemberCard extends StatelessWidget {
  final String label;
  final String userId;
  final bool isMe;

  const _FamilyMemberCard({
    required this.label,
    required this.userId,
    this.isMe = false,
  });

  @override
  Widget build(BuildContext context) {
    final sharingVM = Provider.of<SharingViewModel>(context, listen: false);
    final userProfile = sharingVM.userProfiles[userId];

    return ChangeNotifierProvider(
      create: (_) => HealthDataViewModel()..fetchLatestData(userId),
      child: Card(
        color: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.symmetric(vertical: 8),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Consumer<HealthDataViewModel>(
            builder: (context, vm, _) {
              final data = vm.latestData;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        child: Text(
                          isMe
                              ? (userProfile?.name?[0] ?? 'M')
                              : (userProfile?.name?[0] ?? 'F'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMe
                                ? userProfile?.name ?? "Me"
                                : (userProfile?.name ?? 'Family Member'),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          // Show username OR email safely
                          if (userProfile != null) ...[
                            if (userProfile.username != null &&
                                userProfile.username!.isNotEmpty)
                              Text(
                                '@${userProfile.username}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color:
                                      Colors.cyanAccent, // Highlight username
                                  fontWeight: FontWeight.w500,
                                ),
                              )
                            else if (userProfile.email != null)
                              Text(
                                userProfile.email!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (data != null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _MiniMetric(
                          label: 'BPM',
                          value: data.heartRate?.toString() ?? '--',
                        ),
                        _MiniMetric(
                          label: 'Steps',
                          value: data.steps != null
                              ? '${data.steps! ~/ 1000}K'
                              : '--',
                        ),
                        _MiniMetric(
                          label: 'Temp',
                          value: data.temperature?.toString() ?? '--',
                        ),
                      ],
                    ),
                  if (data != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'Active ${_formatLastActive(data.timestamp)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  if (data == null)
                    const Text(
                      'No data available',
                      style: TextStyle(color: Colors.grey),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _formatLastActive(DateTime? timestamp) {
    if (timestamp == null) return 'unknown';
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} minutes ago';
    if (diff.inHours < 24) return '${diff.inHours} hours ago';
    return '${diff.inDays} days ago';
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  const _MiniMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
      ],
    );
  }
}

// class _PrivacySettingsCard extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     // Replace with real data as needed
//     return Card(
//       color: Theme.of(context).cardColor,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: const [
//             Text(
//               'Privacy Settings',
//               style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
//             ),
//             SizedBox(height: 8),
//             Text(
//               'Data Sharing: Selective',
//               style: TextStyle(fontSize: 14, color: Colors.white70),
//             ),
//             Text(
//               'Emergency Contacts: 2 active',
//               style: TextStyle(fontSize: 14, color: Colors.white70),
//             ),
//             Text(
//               'Auto-sync: Enabled',
//               style: TextStyle(fontSize: 14, color: Colors.white70),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
