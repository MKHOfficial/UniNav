import 'package:material_ui/material_ui.dart';

import '../../core/profile_store.dart';
import '../../theme/app_colors.dart';
import '../navigation/navigation_screen.dart';

class NavigationHistoryScreen extends StatelessWidget {
  const NavigationHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ProfileStore.instance;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Navigation history'),
        actions: [
          AnimatedBuilder(
            animation: store,
            builder: (context, _) => IconButton(
              tooltip: 'Clear history',
              onPressed: store.navigationHistory.isEmpty
                  ? null
                  : () => _confirmClear(context, store),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final history = store.navigationHistory;
          if (history.isEmpty) {
            return const _EmptyProfileList(
              icon: Icons.history_rounded,
              title: 'No routes visited yet',
              message:
                  'Routes will appear here after you open a successful '
                  'navigation route.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: history.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final entry = history[index];
              return ListTile(
                leading: const CircleAvatar(
                  backgroundColor: paleBlue,
                  child: Icon(Icons.route_rounded, color: blue),
                ),
                title: Text(entry.place.name),
                subtitle: Text(
                  '${entry.place.category} · Floor ${entry.place.floor} · '
                  '${_formatDate(entry.visitedAt)}',
                ),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, ProfileStore store) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear navigation history?'),
        content: const Text(
          'This removes all route visits saved on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await store.clearNavigationHistory();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not clear history: $error')),
        );
      }
    }
  }
}

class SavedPlacesScreen extends StatelessWidget {
  const SavedPlacesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ProfileStore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved places')),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final places = store.savedPlaces;
          if (places.isEmpty) {
            return const _EmptyProfileList(
              icon: Icons.bookmark_border_rounded,
              title: 'No saved places',
              message:
                  'Open Explore and tap the bookmark beside a destination '
                  'to save it here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: places.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final place = places[index];
              return ListTile(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => NavigationScreen(
                      destinationId: place.id,
                      destinationName: place.name,
                      destinationCategory: place.category,
                      destinationFloor: place.floor,
                    ),
                  ),
                ),
                leading: const CircleAvatar(
                  backgroundColor: paleBlue,
                  child: Icon(Icons.bookmark_rounded, color: blue),
                ),
                title: Text(place.name),
                subtitle: Text('${place.category} · Floor ${place.floor}'),
                trailing: IconButton(
                  tooltip: 'Remove saved place',
                  onPressed: () => _removePlace(context, store, place),
                  icon: const Icon(Icons.bookmark_remove_outlined, color: blue),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _removePlace(
    BuildContext context,
    ProfileStore store,
    CampusPlace place,
  ) async {
    try {
      await store.toggleSavedPlace(place);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove saved place: $error')),
        );
      }
    }
  }
}

class AccessibilityPreferencesScreen extends StatelessWidget {
  const AccessibilityPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ProfileStore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Accessibility preferences')),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) => ListView(
          children: [
            SwitchListTile(
              value: store.largeText,
              onChanged: (value) => _setLargeText(context, store, value),
              secondary: const Icon(Icons.text_fields_rounded, color: blue),
              title: const Text('Larger text'),
              subtitle: const Text(
                'Increase text size throughout the UniNav app.',
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Text(
                'This preference is saved on this device and applies to '
                'screens opened after the change.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setLargeText(
    BuildContext context,
    ProfileStore store,
    bool value,
  ) async {
    try {
      await store.setLargeText(value);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save this preference: $error')),
        );
      }
    }
  }
}

class _EmptyProfileList extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _EmptyProfileList({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: blue),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ink,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, height: 1.5),
          ),
        ],
      ),
    ),
  );
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute';
}
