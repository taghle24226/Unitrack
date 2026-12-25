part of '../responsive_scaffold.dart';

class BarreFlottante extends StatelessWidget {
  final List<Destination> onglets;
  final String chemin;
  final void Function(String) aller;
  const BarreFlottante(
      {super.key,
      required this.onglets,
      required this.chemin,
      required this.aller});

  @override
  Widget build(BuildContext context) => Verre(
        ombre: true,
        densite: 0.74,
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            height: CadreNavigation._hauteurBarre,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(children: [
                for (final d in onglets)
                  Expanded(child: _onglet(context, d, d.route == chemin)),
              ]),
            ),
          ),
        ),
      );

  Widget _onglet(BuildContext context, Destination d, bool actif) {
    final couleur = actif ? context.accent : context.textSecondaryColor;
    return Semantics(
      selected: actif,
      button: true,
      label: d.label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => aller(d.route),
        child: AnimatedContainer(
          duration: dureeAnimation(context),
          decoration: BoxDecoration(
            color: context.accent
                .withAlpha(actif ? (context.isDark ? 46 : 28) : 0),
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(d.icone, size: 22, color: couleur),
              const SizedBox(height: 2),
              // Texte agrandi : le libellé rétrécit pour tenir dans l'onglet.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(d.court ?? d.label,
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: actif ? FontWeight.w700 : FontWeight.w500,
                          color: couleur)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
