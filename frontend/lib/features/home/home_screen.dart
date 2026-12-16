import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_widgets.dart';
import '../explore/explore_screen.dart';
import '../map/map_screen.dart';
import '../navigation/navigation_screen.dart';

class HomeScreen extends StatefulWidget {
  final String userName;

  const HomeScreen({super.key, this.userName = 'Student'});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> destinations = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Api.get('/api/destinations');
      if (!mounted) return;
      setState(() {
        destinations = (data['destinations'] as List)
            .cast<Map<String, dynamic>>();
        loading = false;
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        error = exception.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.near_me_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 11),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'UniNav',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: navy,
                    ),
                  ),
                  Text(
                    'UNIVERSITY WAYFINDER',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.5,
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No new notifications.')),
                ),
                icon: const Icon(Icons.notifications_none_rounded, color: ink),
              ),
              const CircleAvatar(
                radius: 19,
                backgroundColor: paleBlue,
                child: Icon(Icons.person_rounded, color: blue),
              ),
            ],
          ),
          const SizedBox(height: 27),
          Text(
            'Hello, ${_firstName(widget.userName)}',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Where would you like to go today?',
            style: TextStyle(color: muted, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SearchBox(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const DestinationSearchScreen(),
              ),
            ),
          ),
          const SizedBox(height: 22),
          const _NavigationHero(),
          const SizedBox(height: 25),
          SectionHeading(
            title: 'Explore categories',
            action: 'View all',
            onAction: () => _openCategory(context, 'All'),
          ),
          const SizedBox(height: 13),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.05,
            children: [
              CategoryTile(
                icon: Icons.school_rounded,
                title: 'Classrooms',
                color: Color(0xFF246BFD),
                onTap: () => _openCategory(context, 'Classroom'),
              ),
              CategoryTile(
                icon: Icons.computer_rounded,
                title: 'Labs',
                color: Color(0xFF13A889),
                onTap: () => _openCategory(context, 'Laboratory'),
              ),
              CategoryTile(
                icon: Icons.apartment_rounded,
                title: 'Offices',
                color: Color(0xFF9A65E8),
                onTap: () => _openCategory(context, 'Office'),
              ),
              CategoryTile(
                icon: Icons.local_library_rounded,
                title: 'Library',
                color: Color(0xFFE69A32),
                onTap: () => _openCategory(context, 'Facility'),
              ),
              CategoryTile(
                icon: Icons.place_rounded,
                title: 'All places',
                color: Color(0xFFE16A79),
                onTap: () => _openCategory(context, 'All'),
              ),
              CategoryTile(
                icon: Icons.map_outlined,
                title: 'Campus map',
                color: Color(0xFF718096),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MapScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 25),
          const SectionHeading(
            title: 'Available destinations',
            action: 'Live from API',
          ),
          const SizedBox(height: 10),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null)
            ApiNotice(error!)
          else
            ...destinations.map(
              (destination) => DestinationRow(
                icon: iconForCategory(destination['category'].toString()),
                title: destination['name'].toString(),
                subtitle: 'Academic/Building A · Floor ${destination['floor']}',
                distance: 'View route',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NavigationScreen(
                      destinationId: destination['id'].toString(),
                      destinationName: destination['name'].toString(),
                      destinationCategory: destination['category'].toString(),
                      destinationFloor: int.parse(
                        destination['floor'].toString(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openCategory(BuildContext context, String category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DestinationSearchScreen(initialCategory: category),
      ),
    );
  }

  String _firstName(String name) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return 'Student';
    return trimmedName.split(RegExp(r'\s+')).first;
  }
}

class _NavigationHero extends StatelessWidget {
  const _NavigationHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF153B70), Color(0xFF246BFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: blue.withValues(alpha: .18),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'SMART INDOOR NAVIGATION',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 13),
          const Text(
            'Never get lost\ninside campus.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Find rooms, labs and offices with clear step-by-step guidance.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: .82),
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: navy,
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MapScreen()),
                ),
                icon: const Icon(Icons.navigation_rounded, size: 17),
                label: const Text('Explore campus'),
              ),
              const Spacer(),
              const Icon(
                Icons.location_on_rounded,
                color: Colors.white70,
                size: 42,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
