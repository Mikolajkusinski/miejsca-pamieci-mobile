import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Categories from the server and their copy on the device, for forms offline.

Future<List<Category>> fetchTypes(BuildContext context) =>
    context.read<CatalogRepository>().getTypes();

Future<List<Category>> fetchPeriods(BuildContext context) =>
    context.read<CatalogRepository>().getPeriods();

Future<List<Category>> fetchSortof(BuildContext context) =>
    context.read<CatalogRepository>().getSortofs();

Future<List<Category>> loadTypesFromDevice() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  String? typesJson = prefs.getString('types');
  List<Category> deviceTypes = [];
  if (typesJson != null) {
    List<dynamic> jsonList = jsonDecode(typesJson);
    deviceTypes = jsonList.map((json) => Category.fromJson(json)).toList();
  }
  return deviceTypes;
}

Future<List<Category>> loadPeriodsFromDevice() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  String? periodsJson = prefs.getString('periods');
  List<Category> devicePeriods = [];
  if (periodsJson != null) {
    List<dynamic> jsonList = jsonDecode(periodsJson);
    devicePeriods = jsonList.map((json) => Category.fromJson(json)).toList();
  }
  return devicePeriods;
}

Future<List<Category>> loadSortofsFromDevice() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  String? sortofsJson = prefs.getString('sortofs');
  List<Category> deviceSortofs = [];
  if (sortofsJson != null) {
    List<dynamic> jsonList = jsonDecode(sortofsJson);
    deviceSortofs = jsonList.map((json) => Category.fromJson(json)).toList();
  }
  return deviceSortofs;
}

/// Reads the signed-in user via [SessionStore] (secure storage).
Future<User?> loadUserData() async {
  final session = await const SessionStore().load();
  return session?.user;
}

Future<bool?> loadBoolLocalData(String key) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  var value = prefs.getBool(key);

  if (value == null) {
    return null;
  }

  return value;
}
