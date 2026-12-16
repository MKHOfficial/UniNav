import 'package:material_ui/material_ui.dart';

import '../../core/api.dart';
import '../../core/profile_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_widgets.dart';
import '../navigation/navigation_screen.dart';

class ExploreScreen extends StatefulWidget {
  final String initialCategory;
  const ExploreScreen({super.key, this.initialCategory = 'All'});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final controller = TextEditingController();
  late String category = widget.initialCategory;
  List<Map<String, dynamic>> items = [];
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
        items = (data['destinations'] as List).cast<Map<String, dynamic>>();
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
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = controller.text.toLowerCase();
    final filtered = items.where((item) {
      final matchesQuery =
          '${item['name']} ${item['category']} ${item['floor']}'
              .toLowerCase()
              .contains(query);
      final matchesCategory =
          category == 'All' ||
          item['category'].toString().toLowerCase().contains(
            category.toLowerCase(),
          );
      return matchesQuery && matchesCategory;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 25),
      children: [
        const Text(
          'Find a destination',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Search destinations loaded from FastAPI.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: controller,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Try “Room 205” or “Library”',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(
              onPressed: () {
                controller.clear();
                setState(() {});
              },
              icon: const Icon(Icons.close_rounded),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 17),
        Wrap(
          spacing: 8,
          children: ['All', 'Classroom', 'Laboratory', 'Office', 'Facility']
              .map(
                (value) => ChoiceChip(
                  label: Text(value),
                  selected: category == value,
                  onSelected: (_) => setState(() => category = value),
                  selectedColor: paleBlue,
                  labelStyle: TextStyle(
                    color: category == value ? blue : muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 19),
        const Text(
          'SUGGESTED PLACES',
          style: TextStyle(
            color: muted,
            fontSize: 10,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 9),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(25),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error != null)
          ApiNotice(error!)
        else
          ...filtered.map((item) {
            final id = item['id'].toString();
            final place = CampusPlace(
              id: id,
              name: item['name'].toString(),
              category: item['category'].toString(),
              floor: int.parse(item['floor'].toString()),
            );
            final store = ProfileStore.instance;
            return AnimatedBuilder(
              animation: store,
              builder: (context, _) => DestinationRow(
                icon: iconForCategory(place.category),
                title: place.name,
                subtitle: '${place.category} · Floor ${place.floor}',
                distance: 'View route',
                trailingAction: IconButton(
                  tooltip: store.isSaved(id)
                      ? 'Remove saved place'
                      : 'Save place',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _toggleSavedPlace(context, store, place),
                  icon: Icon(
                    store.isSaved(id)
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: blue,
                  ),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NavigationScreen(
                      destinationId: place.id,
                      destinationName: place.name,
                      destinationCategory: place.category,
                      destinationFloor: place.floor,
                    ),
                  ),
                ),
              ),
            );
          }),
        if (!loading && error == null && filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.all(25),
            child: Center(
              child: Text(
                'No matching destinations found.',
                style: TextStyle(color: muted),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _toggleSavedPlace(
    BuildContext context,
    ProfileStore store,
    CampusPlace place,
  ) async {
    try {
      final saved = await store.toggleSavedPlace(place);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? '${place.name} added to saved places.'
                  : '${place.name} removed from saved places.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update saved places: $error')),
        );
      }
    }
  }
}

class DestinationSearchScreen extends StatelessWidget {
  final String initialCategory;
  const DestinationSearchScreen({super.key, this.initialCategory = 'All'});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Search destinations')),
    body: ExploreScreen(initialCategory: initialCategory),
  );
}
