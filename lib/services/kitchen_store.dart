import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/kitchen_items.dart';

/// Where the kitchen is kept. The app always works from the local copy; a
/// synced store adds changes from other devices through [remote].
abstract interface class KitchenStore {
  Future<KitchenData?> load();
  Future<void> save(KitchenData data);

  /// Newer data from somewhere else. Empty for a store that only lives here.
  Stream<KitchenData> get remote;
}

class LocalKitchenStore implements KitchenStore {
  static const _key = 'kitchen.v2';

  @override
  Future<KitchenData?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (text == null) return null;
    try {
      return KitchenData.fromJson((jsonDecode(text) as Map).cast());
    } catch (e) {
      // Broken data should never stop anyone from cooking.
      debugPrint('Alfredo: saved kitchen could not be read. $e');
      return null;
    }
  }

  @override
  Future<void> save(KitchenData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data.toJson()));
  }

  @override
  Stream<KitchenData> get remote => const Stream.empty();
}

class MemoryKitchenStore implements KitchenStore {
  MemoryKitchenStore([this.data]);
  KitchenData? data;

  @override
  Future<KitchenData?> load() async => data;

  @override
  Future<void> save(KitchenData data) async => this.data = data;

  @override
  Stream<KitchenData> get remote => const Stream.empty();
}
