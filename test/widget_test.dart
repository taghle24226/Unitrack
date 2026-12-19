import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';

import 'aide.dart';

void main() {
  testWidgets('UniTrack app smoke test', (WidgetTester tester) async {
    final app = await AppTest.lancer(tester);
    expect(app.chemin, AppRoutes.login);
    expect(find.text('UniTrack'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
