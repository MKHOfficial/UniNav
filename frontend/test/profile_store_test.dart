import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uninav/core/profile_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'saved places, history, and preferences persist on this device',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final store = ProfileStore(preferences);
      const place = CampusPlace(
        id: 'room_205',
        name: 'Room 205',
        category: 'Classroom',
        floor: 2,
      );

      await store.load();
      await store.setLargeText(true);
      expect(await store.toggleSavedPlace(place), isTrue);
      await store.recordNavigation(place);

      final restoredStore = ProfileStore(preferences);
      await restoredStore.load();

      expect(restoredStore.largeText, isTrue);
      expect(restoredStore.savedPlaces, [place]);
      expect(restoredStore.navigationHistory.single.place, place);

      await restoredStore.clearNavigationHistory();
      expect(restoredStore.navigationHistory, isEmpty);
    },
  );

  test('saved places are isolated by account', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = ProfileStore(preferences);
    const place = CampusPlace(
      id: 'room_205',
      name: 'Room 205',
      category: 'Classroom',
      floor: 2,
    );

    await store.loadForUser(10);
    await store.toggleSavedPlace(place);
    await store.loadForUser(11);
    expect(store.savedPlaces, isEmpty);
    await store.loadForUser(10);
    expect(store.savedPlaces, [place]);
  });
}
