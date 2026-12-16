import 'package:material_ui/material_ui.dart';

import '../../core/auth_store.dart';
import '../../core/profile_store.dart';
import '../../theme/app_colors.dart';
import 'profile_detail_screens.dart';

class ProfileScreen extends StatelessWidget {
  final AuthUser user;
  final Future<void> Function() onSignOut;

  const ProfileScreen({super.key, required this.user, required this.onSignOut});

  @override
  Widget build(BuildContext context) {
    final store = ProfileStore.instance;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              const CircleAvatar(
                radius: 34,
                backgroundColor: paleBlue,
                child: Icon(Icons.person_rounded, size: 36, color: blue),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontSize: 20,
                        color: ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (user.phoneNumber != null)
                      Text(
                        user.phoneNumber!,
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    if (user.email != null)
                      Text(
                        user.email!,
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${user.emailFormatValidated ? 'Email format valid' : 'Email format unchecked'}'
              ' · ${user.emailVerified ? 'Inbox ownership verified' : 'Inbox ownership not verified'}'
              ' · ${user.phoneVerified ? 'Phone verified' : 'Phone not verified'}'
              ' · ${user.universityVerified ? 'UOG student verified' : 'UOG enrollment not verified'}',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'YOUR CAMPUS ACTIVITY',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ActivityCard(
                  icon: Icons.history_rounded,
                  label: 'Routes visited',
                  value: '${store.navigationHistory.length}',
                  onTap: () =>
                      _openPage(context, const NavigationHistoryScreen()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActivityCard(
                  icon: Icons.bookmark_rounded,
                  label: 'Saved places',
                  value: '${store.savedPlaces.length}',
                  onTap: () => _openPage(context, const SavedPlacesScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'PREFERENCES & SUPPORT',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          _ProfileAction(
            icon: Icons.accessibility_new_rounded,
            title: 'Accessibility preferences',
            subtitle: 'Adjust text size',
            onTap: () =>
                _openPage(context, const AccessibilityPreferencesScreen()),
          ),
          _ProfileAction(
            icon: Icons.help_outline_rounded,
            title: 'Help and support',
            subtitle: 'Using UniNav and troubleshooting',
            onTap: () => _showHelp(context),
          ),
          _ProfileAction(
            icon: Icons.info_outline_rounded,
            title: 'About UniNav',
            subtitle: 'Prototype information and limitations',
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'UniNav',
              applicationVersion: 'D1 prototype',
              applicationIcon: const Icon(
                Icons.near_me_rounded,
                color: blue,
                size: 36,
              ),
              children: const [
                Text(
                  'UniNav supports Gmail and UOG email addresses. Google '
                  'Sign-In can create an account without a phone number or '
                  'password; email/password registration remains available. '
                  'Passwords are stored as Argon2 hashes in MongoDB.',
                ),
                SizedBox(height: 12),
                Text(
                  'Google Sign-In verifies control of the Google account. '
                  'A UOG email address alone does not confirm UOG enrollment.',
                ),
              ],
            ),
          ),
          _ProfileAction(
            icon: Icons.logout_rounded,
            title: 'Sign out',
            subtitle: 'End this UniNav session',
            onTap: () => _confirmSignOut(context),
          ),
        ],
      ),
    );
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Use the same Google account or your email and password to sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await onSignOut();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not sign out securely: $error')),
        );
      }
    }
  }

  void _showHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Help and support'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('To find a place:'),
            SizedBox(height: 8),
            Text('1. Search for a room or choose a destination.'),
            Text('2. Request a route from your selected starting point.'),
            Text('3. Follow the route instructions shown on screen.'),
            SizedBox(height: 14),
            Text(
              'If campus data is unavailable, check that the UniNav backend '
              'is running. This prototype does not provide live indoor '
              'positioning, phone verification, or independent verification '
              'of UOG enrollment.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _ActivityCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Icon(icon, color: blue),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProfileAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ProfileAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: blue),
    title: Text(
      title,
      style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(subtitle, style: const TextStyle(color: muted)),
    trailing: const Icon(Icons.chevron_right_rounded, color: muted),
    onTap: onTap,
  );
}
