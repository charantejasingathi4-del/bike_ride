import 'package:flutter_test/flutter_test.dart';
import 'package:rydgo/main.dart';

void main() {
  testWidgets('RYDGO app starts on phone OTP authentication screen', (tester) async {
    await tester.pumpWidget(const RydgoApp());
    expect(find.text('RYDGO'), findsOneWidget);
    expect(find.text('Welcome to RYDGO'), findsOneWidget);
    expect(find.text('Phone OTP'), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);
  });
}
