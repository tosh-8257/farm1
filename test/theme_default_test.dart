import 'package:farm/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no saved choice -> obsidian dark is the default', () {
    expect(resolveThemeMode(null, null), ThemeMode.dark);
  });

  test('explicit light choice is respected', () {
    expect(resolveThemeMode('light', null), ThemeMode.light);
    expect(resolveThemeMode(null, false), ThemeMode.light);
    expect(resolveThemeMode(null, 'light'), ThemeMode.light);
  });

  test('explicit dark choice stays dark', () {
    expect(resolveThemeMode('dark', null), ThemeMode.dark);
    expect(resolveThemeMode(null, true), ThemeMode.dark);
  });

  test('system mode resolves to the dark default', () {
    final state = FFAppState();
    state.themeMode = ThemeMode.system;
    expect(state.themeMode, ThemeMode.dark);
  });
}
