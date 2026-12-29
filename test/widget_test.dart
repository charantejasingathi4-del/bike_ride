import 'package:flutter_test/flutter_test.dart';
import 'package:rydgo/main.dart';

void main() {
  testWidgets('RYDGO app starts on authentication screen', (tester) async {
    await tester.pumpWidget(const RydgoApp());
    expect(find.text('RYDGO'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
