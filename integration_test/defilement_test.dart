import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:uni_track/core/theme/app_theme.dart';
import 'package:uni_track/core/widgets/ui.dart';
import 'package:uni_track/core/widgets/verre.dart';

/// Durée des images pendant un défilement, avec et sans verre. À lancer en
/// Profile : le mode Debug ne donne aucune mesure utile.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final opaque in [false, true]) {
    testWidgets('défilement ${opaque ? 'opaque' : 'verre'}', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.theme(Brightness.light),
        home: Affichage(
          opaque: opaque,
          child: FondHalos(
            child: Builder(
              builder: (context) => PageListe(
                titre: 'Défilement',
                accueil: '/',
                body: Stack(children: [
                  ListView.builder(
                    padding: margesPage(context, sousBarre: true),
                    itemCount: 300,
                    itemBuilder: (_, i) => Carte(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                          leading: const Icon(Icons.assignment_rounded),
                          title: Text('Devoir fictif $i'),
                          subtitle: const Text('Algorithmique · demain')),
                    ),
                  ),
                  const Positioned(
                      left: 16,
                      right: 16,
                      bottom: 24,
                      child: Verre(ombre: true, child: SizedBox(height: 68))),
                ]),
              ),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      await binding.watchPerformance(() async {
        for (var i = 0; i < 6; i++) {
          await t.fling(
              find.byType(ListView), Offset(0, i < 4 ? -500 : 500), 2500);
          await t.pumpAndSettle();
        }
      }, reportKey: opaque ? 'opaque' : 'verre');
    });
  }
}
