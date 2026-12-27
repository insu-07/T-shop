import 'package:flutter_test/flutter_test.dart';
import 'package:t_shop/app/app.dart';

void main() {
  testWidgets('T Shop dashboard loads', (tester) async {
    await tester.pumpWidget(const TShopApp());

    expect(find.text('T Shop'), findsOneWidget);
    expect(find.text('Shop overview'), findsOneWidget);
  });
}
