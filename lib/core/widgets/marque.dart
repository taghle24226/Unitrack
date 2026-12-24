import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Logo UniTrack. Ses couleurs ne changent pas avec l'espace connecté.
class LogoUniTrack extends StatelessWidget {
  final double taille;
  final bool complet;
  const LogoUniTrack({super.key, this.taille = 80}) : complet = true;
  const LogoUniTrack.compact({super.key, required this.taille})
      : complet = false;

  @override
  Widget build(BuildContext context) {
    final signe = ExcludeSemantics(
      child: Container(
        width: taille,
        height: taille,
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(taille * 0.3),
          boxShadow: [
            if (complet)
              BoxShadow(
                color: AppColors.primary.withAlpha(70),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
          ],
        ),
        child: Icon(Icons.school_rounded,
            color: Colors.white, size: taille * 0.525),
      ),
    );
    if (!complet) return signe;
    return Column(
      children: [
        signe,
        const SizedBox(height: 18),
        Text('UniTrack',
            style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: context.textPrimaryColor,
                letterSpacing: -1)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text('Smart Student Manager',
              style: TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3)),
        ),
      ],
    );
  }
}
