import 'package:flutter_test/flutter_test.dart';
import 'package:t_shop/app/app.dart';

void main() {
  testWidgets('T Shop login screen loads', (tester) async {
    await tester.pumpWidget(const TShopApp());

    expect(find.text('T Shop'), findsOneWidget);
    expect(find.text('Admin / Cook / Waiter sign in'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });
}
