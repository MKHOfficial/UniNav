import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_widgets.dart';
import 'floor_plan_painter.dart';
import '../navigation/navigation_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  int floor = 2;
  final List<int> floors = [];
  List<Map<String, dynamic>> startNodes = [];
  List<Map<String, dynamic>> destinations = [];
  List<Map<String, dynamic>> mapNodes = [];
  List<Map<String, dynamic>> mapEdges = [];
  String startNode = 'entrance';
  String destinationId = 'room_205';
  String? error;
  Map<String, dynamic>? route;
  bool loading = true;
  bool calculating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final responses = await Future.wait([
        Api.get('/api/destinations'),
        Api.get('/api/start-nodes'),
        Api.get('/api/buildings'),
        Api.get('/api/map'),
      ]);
      if (!mounted) return;
      setState(() {
        destinations = (responses[0]['destinations'] as List)
            .cast<Map<String, dynamic>>();
        startNodes = (responses[1]['start_nodes'] as List)
            .cast<Map<String, dynamic>>();
        mapNodes = (responses[3]['nodes'] as List).cast<Map<String, dynamic>>();
        mapEdges = (responses[3]['edges'] as List).cast<Map<String, dynamic>>();
        final buildings = responses[2]['buildings'] as List;
        floors
          ..clear()
          ..addAll(
            (buildings.first['floors'] as List).map((value) => value as int),
          );
        if (floors.isNotEmpty) floor = floors.first;
        if (startNodes.isNotEmpty) {
          startNode = startNodes.first['id'].toString();
        }
        if (destinations.isNotEmpty) {
          destinationId = destinations.first['id'].toString();
        }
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

  Future<void> _calculateRoute() async {
    setState(() {
      calculating = true;
      error = null;
      route = null;
    });
    try {
      final result = await Api.post('/api/route', {
        'start_node': startNode,
        'destination_id': destinationId,
      });
      if (!mounted) return;
      setState(() => route = result);
    } catch (exception) {
      if (!mounted) return;
      setState(() => error = exception.toString());
    } finally {
      if (mounted) setState(() => calculating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleDestinations = destinations
        .where((destination) => destination['floor'] == floor)
        .toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Campus map',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Academic Block · Indoor layout',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 17),
          if (floors.length > 1)
            Row(
              children: [
                const Text(
                  'SELECT FLOOR',
                  style: TextStyle(
                    color: muted,
                    fontSize: 10,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                ...floors.map(
                  (value) => Padding(
                    padding: const EdgeInsets.only(left: 7),
                    child: ChoiceChip(
                      label: Text('Floor $value'),
                      selected: floor == value,
                      onSelected: (_) => setState(() {
                        floor = value;
                        route = null;
                        if (!destinations.any(
                          (destination) =>
                              destination['id'].toString() == destinationId &&
                              destination['floor'] == value,
                        )) {
                          final onFloor = destinations.where(
                            (destination) => destination['floor'] == value,
                          );
                          if (onFloor.isNotEmpty) {
                            destinationId = onFloor.first['id'].toString();
                          }
                        }
                      }),
                      selectedColor: paleBlue,
                      labelStyle: TextStyle(
                        color: floor == value ? blue : muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          SizedBox(
            height: 300,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.layers_outlined, color: blue, size: 18),
                      const SizedBox(width: 7),
                      Text(
                        'Academic Block · Floor $floor',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.fullscreen_rounded, color: muted),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: CustomPaint(
                      painter: FloorPlanPainter(
                        route: route,
                        nodes: mapNodes,
                        edges: mapEdges,
                        destinations: visibleDestinations,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const Row(
                    children: [
                      Icon(Icons.circle, size: 9, color: blue),
                      SizedBox(width: 5),
                      Text(
                        'Route',
                        style: TextStyle(fontSize: 10, color: muted),
                      ),
                      SizedBox(width: 15),
                      Icon(Icons.square, size: 9, color: Color(0xFFE9EEF5)),
                      SizedBox(width: 5),
                      Text(
                        'Destinations',
                        style: TextStyle(fontSize: 10, color: muted),
                      ),
                      Spacer(),
                      Text(
                        'Illustrative map',
                        style: TextStyle(fontSize: 9, color: muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (loading)
            const LinearProgressIndicator()
          else if (error != null)
            ApiNotice(error!)
          else ...[
            DropdownButtonFormField<String>(
              initialValue: startNode,
              decoration: const InputDecoration(
                labelText: 'Starting point',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(),
              ),
              items: startNodes
                  .map(
                    (node) => DropdownMenuItem(
                      value: node['id'].toString(),
                      child: Text(node['name'].toString()),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  startNode = value;
                  route = null;
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue:
                  visibleDestinations.any(
                    (destination) =>
                        destination['id'].toString() == destinationId,
                  )
                  ? destinationId
                  : null,
              decoration: const InputDecoration(
                labelText: 'Destination',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(),
              ),
              items: visibleDestinations
                  .map(
                    (destination) => DropdownMenuItem(
                      value: destination['id'].toString(),
                      child: Text(destination['name'].toString()),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  destinationId = value;
                  route = null;
                });
              },
            ),
            const SizedBox(height: 10),
            if (route != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${route!['distance_m']} m · ${route!['estimated_minutes']} min · A* route',
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: loading || calculating || visibleDestinations.isEmpty
                  ? null
                  : route == null
                  ? _calculateRoute
                  : () {
                      final destination = destinations.firstWhere(
                        (item) => item['id'].toString() == destinationId,
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NavigationScreen(
                            destinationId: destinationId,
                            destinationName: destination['name'].toString(),
                            destinationCategory: destination['category']
                                .toString(),
                            destinationFloor: int.parse(
                              destination['floor'].toString(),
                            ),
                            startNode: startNode,
                            initialRoute: route,
                            mapNodes: mapNodes,
                            mapEdges: mapEdges,
                            destinations: visibleDestinations,
                          ),
                        ),
                      );
                    },
              icon: calculating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      route == null
                          ? Icons.route_rounded
                          : Icons.navigation_rounded,
                    ),
              label: Text(
                calculating
                    ? 'Calculating route...'
                    : route == null
                    ? 'Calculate route'
                    : 'Start navigation',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
