import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/widgets/ui.dart';
import 'package:uni_track/services/auth_service.dart';
import 'package:uni_track/services/backend.dart';

void main() {
  const incident = RefusBackend('interne', 'détail', reference: 'UT-ABCD2345');

  test('la référence de l\'application est acceptée par le serveur', () {
    final vues = {for (var i = 0; i < 200; i++) nouvelleReference()};
    expect(vues, hasLength(200));
    for (final r in vues) {
      expect(formeReference.stringMatch(r), r);
    }
  });

  test('seul un incident affiche sa référence', () {
    expect(messageErreur(incident), contains('UT-ABCD2345'));
    expect(
        messageErreur(
            const RefusBackend('campus', '', reference: 'UT-ABCD2345')),
        isNot(contains('UT-')));
  });

  testWidgets('« Copier la référence » copie la référence seule',
      (tester) async {
    String? copie;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (appel) async {
      if (appel.method == 'Clipboard.setData') {
        copie = (appel.arguments as Map)['text'] as String;
      }
      return null;
    });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(children: [
      BandeauErreur(messageErreur(incident)),
      const BandeauErreur('Champ manquant'),
    ]))));
    expect(find.text('Copier la référence'), findsOneWidget);
    await tester.tap(find.text('Copier la référence'));
    await tester.pump();
    expect(copie, 'UT-ABCD2345');
  });
}
