import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import '../../core/profile_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_widgets.dart';
import '../map/floor_plan_painter.dart';
import 'ar_preview_screen.dart';

class NavigationScreen extends StatefulWidget {
  final String destinationId;
  final String destinationName;
  final String destinationCategory;
  final int destinationFloor;
  final String startNode;
  final Map<String, dynamic>? initialRoute;
  final List<Map<String, dynamic>> mapNodes;
  final List<Map<String, dynamic>> mapEdges;
  final List<Map<String, dynamic>> destinations;

  const NavigationScreen({
    super.key,
    required this.destinationId,
    required this.destinationName,
    this.destinationCategory = 'Destination',
    this.destinationFloor = 0,
    this.startNode = 'entrance',
    this.initialRoute,
    this.mapNodes = const [],
    this.mapEdges = const [],
    this.destinations = const [],
  });

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  Map<String, dynamic>? route;
  bool loading = true;
  String? error;
  String? mapError;
  bool _historyRecorded = false;
  late List<Map<String, dynamic>> mapNodes;
  late List<Map<String, dynamic>> mapEdges;
  late List<Map<String, dynamic>> destinations;

  @override
  void initState() {
    super.initState();
    mapNodes = widget.mapNodes;
    mapEdges = widget.mapEdges;
    destinations = widget.destinations;
    if (mapNodes.isEmpty || mapEdges.isEmpty || destinations.isEmpty) {
      _loadMapData();
    }
    route = widget.initialRoute;
    loading = widget.initialRoute == null;
    if (widget.initialRoute == null) {
      _loadRoute();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _recordNavigation();
      });
    }
  }

  Future<void> _loadMapData() async {
    try {
      final responses = await Future.wait([
        Api.get('/api/map'),
        Api.get('/api/destinations'),
      ]);
      if (!mounted) return;
      setState(() {
        mapNodes = (responses[0]['nodes'] as List).cast<Map<String, dynamic>>();
        mapEdges = (responses[0]['edges'] as List).cast<Map<String, dynamic>>();
        destinations = (responses[1]['destinations'] as List)
            .cast<Map<String, dynamic>>();
        mapError = null;
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() => mapError = exception.toString());
    }
  }

  Future<void> _loadRoute() async {
    try {
      final data = await Api.post('/api/route', {
        'start_node': widget.startNode,
        'destination_id': widget.destinationId,
      });
      if (!mounted) return;
      setState(() {
        route = data;
        loading = false;
      });
      await _recordNavigation();
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        error = exception.toString();
        loading = false;
      });
    }
  }

  Future<void> _recordNavigation() async {
    if (_historyRecorded) return;
    _historyRecorded = true;
    try {
      await ProfileStore.instance.recordNavigation(
        CampusPlace(
          id: widget.destinationId,
          name: widget.destinationName,
          category: widget.destinationCategory,
          floor: widget.destinationFloor,
        ),
      );
    } catch (exception) {
      _historyRecorded = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save route history: $exception')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final instructions =
        (route?['instructions'] as List<dynamic>?)
            ?.map((item) => item.toString())
            .toList() ??
        const <String>[];
    final visibleInstructions = instructions.take(5).toList();

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        title: const Text(
          'Navigation',
          style: TextStyle(fontWeight: FontWeight.w800, color: ink),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: navy,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'YOUR DESTINATION',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  widget.destinationName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                if (loading)
                  const Text(
                    'Calculating route...',
                    style: TextStyle(color: Colors.white70),
                  )
                else if (error != null)
                  Text(
                    'Route unavailable',
                    style: const TextStyle(color: Colors.white70),
                  )
                else
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: Colors.white70,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${route!['estimated_minutes']} min',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 18),
                      const Icon(
                        Icons.route_rounded,
                        color: Colors.white70,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${route!['distance_m']} metres',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            height: 210,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: CustomPaint(
              painter: FloorPlanPainter(
                route: route,
                nodes: mapNodes,
                edges: mapEdges,
                destinations: destinations,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          if (mapError != null) ...[
            const SizedBox(height: 10),
            ApiNotice('Could not load the map layout: $mapError'),
          ],
          const SizedBox(height: 18),
          if (error != null) ApiNotice(error!),
          if (instructions.isNotEmpty)
            ...visibleInstructions.asMap().entries.map(
              (entry) => StepRow(
                number: '${entry.key + 1}',
                title: entry.value,
                subtitle:
                    'FastAPI · ${entry.key == visibleInstructions.length - 1 ? 'Destination' : 'Continue route'}',
                active: entry.key == 0,
              ),
            ),
          const SizedBox(height: 15),
          OutlinedButton.icon(
            onPressed: route == null
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ArPreviewScreen(
                        destinationName: widget.destinationName,
                        instruction: instructions.isEmpty
                            ? 'Follow the route to your destination.'
                            : instructions.length > 1
                            ? instructions[1]
                            : instructions.first,
                      ),
                    ),
                  ),
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text('Open AR guidance'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'D1 prototype — live indoor positioning is not connected.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
