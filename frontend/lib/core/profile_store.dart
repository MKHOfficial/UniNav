import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CampusPlace {
  final String id;
  final String name;
  final String category;
  final int floor;

  const CampusPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.floor,
  });

  factory CampusPlace.fromJson(Map<String, dynamic> json) => CampusPlace(
    id: json['id'] as String,
    name: json['name'] as String,
    category: json['category'] as String,
    floor: json['floor'] as int,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'floor': floor,
  };

  @override
  bool operator ==(Object other) =>
      other is CampusPlace &&
      other.id == id &&
      other.name == name &&
      other.category == category &&
      other.floor == floor;

  @override
  int get hashCode => Object.hash(id, name, category, floor);
}

class NavigationHistoryEntry {
  final CampusPlace place;
  final DateTime visitedAt;

  const NavigationHistoryEntry({required this.place, required this.visitedAt});

  factory NavigationHistoryEntry.fromJson(Map<String, dynamic> json) =>
      NavigationHistoryEntry(
        place: CampusPlace.fromJson(
          Map<String, dynamic>.from(json['place'] as Map),
        ),
        visitedAt: DateTime.parse(json['visitedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
    'place': place.toJson(),
    'visitedAt': visitedAt.toIso8601String(),
  };
}

class ProfileStore extends ChangeNotifier {
  static final ProfileStore instance = ProfileStore();

  ProfileStore([SharedPreferences? preferences]) : _preferences = preferences;

  static const _historyLimit = 50;

  SharedPreferences? _preferences;
  Future<void>? _loadFuture;
  String _scope = 'local';
  bool _largeText = false;
  List<CampusPlace> _savedPlaces = [];
  List<NavigationHistoryEntry> _navigationHistory = [];

  bool get largeText => _largeText;
  List<CampusPlace> get savedPlaces => List.unmodifiable(_savedPlaces);
  List<NavigationHistoryEntry> get navigationHistory =>
      List.unmodifiable(_navigationHistory);

  Future<void> load() => _loadFuture ??= _loadPreferences();

  Future<void> reload() async {
    _loadFuture = null;
    await load();
  }

  Future<void> loadForUser(int userId) {
    final userScope = 'user_$userId';
    if (_scope != userScope) {
      _scope = userScope;
      _largeText = false;
      _savedPlaces = [];
      _navigationHistory = [];
      _loadFuture = null;
    }
    return load();
  }

  Future<void> _loadPreferences() async {
    _preferences ??= await SharedPreferences.getInstance();
    final preferences = _preferences!;
    final savedPlaces = _decodeList(preferences.getString(_savedPlacesKey))
        .map(CampusPlace.fromJson)
        .toList();
    final history = _decodeList(preferences.getString(_navigationHistoryKey))
        .map(NavigationHistoryEntry.fromJson)
        .toList();

    _largeText = preferences.getBool(_largeTextKey) ?? false;
    _savedPlaces = savedPlaces;
    _navigationHistory = history;
    notifyListeners();
  }

  Future<void> setLargeText(bool value) async {
    await load();
    final saved = await _preferences!.setBool(_largeTextKey, value);
    if (!saved) throw StateError('Could not save the text-size preference.');
    _largeText = value;
    notifyListeners();
  }

  bool isSaved(String placeId) =>
      _savedPlaces.any((place) => place.id == placeId);

  Future<bool> toggleSavedPlace(CampusPlace place) async {
    await load();
    final updated = List<CampusPlace>.of(_savedPlaces);
    final existingIndex = updated.indexWhere(
      (savedPlace) => savedPlace.id == place.id,
    );
    final isNowSaved = existingIndex == -1;
    if (isNowSaved) {
      updated.insert(0, place);
    } else {
      updated.removeAt(existingIndex);
    }
    await _writeJsonList(
      _savedPlacesKey,
      updated.map((savedPlace) => savedPlace.toJson()).toList(),
    );
    _savedPlaces = updated;
    notifyListeners();
    return isNowSaved;
  }

  Future<void> recordNavigation(CampusPlace place) async {
    await load();
    final updated = [
      NavigationHistoryEntry(place: place, visitedAt: DateTime.now()),
      ..._navigationHistory,
    ].take(_historyLimit).toList();
    await _writeJsonList(
      _navigationHistoryKey,
      updated.map((entry) => entry.toJson()).toList(),
    );
    _navigationHistory = updated;
    notifyListeners();
  }

  Future<void> clearNavigationHistory() async {
    await load();
    await _writeJsonList(_navigationHistoryKey, []);
    _navigationHistory = [];
    notifyListeners();
  }

  Future<void> _writeJsonList(String key, List<Map<String, dynamic>> value) =>
      _writeProfileString(key, jsonEncode(value));

  String get _largeTextKey => 'profile.$_scope.largeText';
  String get _savedPlacesKey => 'profile.$_scope.savedPlaces';
  String get _navigationHistoryKey => 'profile.$_scope.navigationHistory';

  Future<void> _writeProfileString(String key, String value) async {
    final saved = await _preferences!.setString(key, value);
    if (!saved) throw StateError('Could not save profile data.');
  }

  List<Map<String, dynamic>> _decodeList(String? raw) {
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Stored profile data is not a list.');
    }
    return decoded.map((value) {
      if (value is! Map) {
        throw const FormatException('Stored profile entry is invalid.');
      }
      return Map<String, dynamic>.from(value);
    }).toList();
  }
}
