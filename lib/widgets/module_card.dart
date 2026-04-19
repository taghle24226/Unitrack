import 'package:flutter/material.dart';

import '../models/module_model.dart';
import '../models/matiere_model.dart';

class ModuleCard extends StatelessWidget {
  final ModuleModel module;
  final List<MatiereModel> matieres;
  final VoidCallback? onMatiereTab;

  const ModuleCard({
    super.key,
    required this.module,
    required this.matieres,
    this.onMatiereTab,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header module
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: module.couleur,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                module.nom,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '${module.creditsTotal} cr.',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
        // Matières du module
        ...matieres.map((m) => _MatiereRow(
              matiere: m,
              color: module.couleur,
            )),
      ],
    );
  }
}

class _MatiereRow extends StatelessWidget {
  final MatiereModel matiere;
  final Color color;

  const _MatiereRow({required this.matiere, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE0E0E0), width: 0.5),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 56,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                bottomLeft: Radius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  matiere.nom,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'Coef. ${matiere.coefficient} - ${matiere.credits} cr.',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: matiere.estActive
                    ? const Color(0xFFE1F5EE)
                    : const Color(0xFFF1EFE8),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                matiere.estActive ? 'Active' : 'Archivée',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: matiere.estActive
                      ? const Color(0xFF0F6E56)
                      : const Color(0xFF5F5E5A),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
