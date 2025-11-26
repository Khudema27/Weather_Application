import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weather_app/main.dart';

void main() {
  testWidgets('WeatherApp smoke test', (WidgetTester tester) async {
    // Build our WeatherApp widget
    await tester.pumpWidget(WeatherApp());

    // Check if the app loads the main screen
    expect(find.text('Weather'), findsOneWidget); // AppBar title

    // Since API calls are async, no counter exists here
    // Just verifying the app loads without crashing
  });
}
