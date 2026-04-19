class AppRoutes {
  AppRoutes._();

  static const login = '/';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';

  static const dashboardEtudiant = '/etudiant/dashboard';
  static const dashboardEnseignant = '/enseignant/dashboard';
  static const dashboardScolarite = '/scolarite/dashboard';

  static const matieres = '/etudiant/matieres';
  static const matiereDetail = '/etudiant/matieres/:id';

  static const coursDetail = '/etudiant/cours/:id';

  static const devoirs = '/etudiant/devoirs';
  static const rendu = '/etudiant/devoirs/:id/rendu';

  static const notes = '/etudiant/notes';

  static const absences = '/etudiant/absences';

  static const edt = '/etudiant/edt';

  static const chatList = '/chat';
  static const chatRoom = '/chat/:id';

  static const bulletin = '/etudiant/bulletin';

  static const prediction = '/etudiant/ia/prediction';
  static const simulateur = '/etudiant/ia/simulateur';

  static const creerCours = '/enseignant/cours/creer';
  static const creerDevoir = '/enseignant/devoirs/creer';
  static const corrigerRendu = '/enseignant/rendus/:id';
  static const saisirNotes = '/enseignant/notes/:matiereId';
  static const saisirAbsences = '/enseignant/absences/:matiereId';
  static const edtEnseignant = '/enseignant/edt';

  static const configCalcul = '/scolarite/config';
  static const credits = '/scolarite/credits';
  static const publierResultats = '/scolarite/resultats';
  static const publierEdt = '/scolarite/edt';

  static const profil = '/etudiant/profil';
  static const profilEnseignant = '/enseignant/profil';
  static const profilScolarite = '/scolarite/profil';
  static const notifications = '/notifications';
  static const settings = '/settings';
}
