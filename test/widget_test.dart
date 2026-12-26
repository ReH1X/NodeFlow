import 'package:flutter_test/flutter_test.dart';
import 'package:nodeflow/main.dart';

void main() {
  testWidgets('NodeFlow editor opens', (tester) async {
    await tester.pumpWidget(const NodeFlowApp());
    expect(find.text('NodeFlow'), findsOneWidget);
    expect(find.textContaining('Один палец'), findsOneWidget);
  });
}
