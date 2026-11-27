import "package:flutter/foundation.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Product names are shown in English or Tamil. The choice is remembered.
final tamilEnabled = ValueNotifier<bool>(false);

Future<void> loadPreferences() async {
  final prefs = await SharedPreferences.getInstance();
  tamilEnabled.value = prefs.getBool("tamil") ?? false;
}

Future<void> setTamil(bool value) async {
  tamilEnabled.value = value;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool("tamil", value);
}
