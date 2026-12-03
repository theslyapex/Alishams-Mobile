import 'package:alishams_mobile/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://test-project.supabase.co',
      anonKey: 'test-anon-key',
    );
  });

  testWidgets('ALISHAMS app boots', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FlutterGoApp()));
    await tester.pump();
    expect(find.byType(FlutterGoApp), findsOneWidget);
  });
}
