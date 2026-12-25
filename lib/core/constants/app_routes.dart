class AppRoutes {
  AppRoutes._();

  static const splash = '/splash';
  static const login = '/';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';

  /// Étudiant dont l'établissement n'a pas encore fixé la promotion.
  static const sansPromotion = '/sans-promotion';

  /// Mes établissements : en changer, en rejoindre un.
  static const etablissements = '/etablissements';
  static const rejoindre = '/rejoindre';

  // Pages ouvertes à tous, sans compte.
  static const invitation = '/invitation/:jeton';
  static const offres = '/offres';
  static const suiviDemande = '/offres/suivi';
  static const candidature = '/candidature';
  static const verifier = '/verifier';

  // Console du propriétaire.
  static const console = '/platform';
  static const consoleEtablissements = '/platform/etablissements';
  static const consoleEtablissement = '/platform/etablissements/:id';
  static const consoleOffres = '/platform/offres';
  static const consoleDemande = '/platform/offres/demandes/:id';
  static const consoleFacturation = '/platform/facturation';
  static const consoleFacture = '/platform/facturation/:id';
  static const consoleAssistance = '/platform/assistance';
  static const consoleTicket = '/platform/assistance/:inst/:id';
  static const consoleReseau = '/platform/reseau';
  static const consoleParametres = '/platform/parametres';

  static const dashboardEtudiant = '/etudiant/dashboard';
  static const dashboardEnseignant = '/enseignant/dashboard';
  static const dashboardScolarite = '/scolarite/dashboard';

  static const aujourdhui = '/etudiant/aujourdhui';
  static const recherche = '/etudiant/recherche';
  static const assistant = '/etudiant/assistant';
  static const rechercheEnseignant = '/enseignant/recherche';

  static const matieres = '/etudiant/matieres';
  static const matiereDetail = '/etudiant/matieres/:id';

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

  static const coursEnseignant = '/enseignant/cours';
  static const creerCours = '/enseignant/cours/creer';
  static const creerDevoir = '/enseignant/devoirs/creer';
  static const rendus = '/enseignant/rendus';
  static const corrigerRendu = '/enseignant/rendus/:id';
  static const notesEnseignant = '/enseignant/notes';
  static const saisirNotes = '/enseignant/notes/:matiereId';
  static const absencesEnseignant = '/enseignant/absences';
  static const saisirAbsences = '/enseignant/absences/:matiereId';
  static const edtEnseignant = '/enseignant/edt';
  static const mesHeures = '/enseignant/heures';

  /// UniTrack Connect, côté enseignant et côté établissement.
  static const opportunites = '/enseignant/opportunites';
  static const recrutement = '/scolarite/recrutement';

  static const configCalcul = '/scolarite/config';
  static const credits = '/scolarite/credits';
  static const publierResultats = '/scolarite/resultats';
  static const publierEdt = '/scolarite/edt';
  static const examens = '/scolarite/examens';
  static const charge = '/scolarite/charge';
  static const utilisateurs = '/scolarite/utilisateurs';
  static const statistiques = '/scolarite/statistiques';

  static const etudiantsScolarite = '/scolarite/etudiants';
  static const candidatures = '/scolarite/candidatures';
  static const structure = '/scolarite/structure';
  static const classesScolarite = '/scolarite/classes';
  static const documents = '/scolarite/documents';
  static const reclamations = '/scolarite/reclamations';
  static const frais = '/scolarite/frais';
  static const parametres = '/scolarite/parametres';
  static const demarrage = '/scolarite/demarrage';
  static const abonnement = '/scolarite/abonnement';
  static const assistance = '/scolarite/assistance';
  static const export = '/scolarite/export';

  static const classesEtudiant = '/etudiant/classes';
  static const classesEnseignant = '/enseignant/classes';
  static const demarches = '/etudiant/demarches';

  static const profil = '/etudiant/profil';
  static const profilEnseignant = '/enseignant/profil';
  static const profilScolarite = '/scolarite/profil';
  static const notifications = '/notifications';
  static const settings = '/settings';
}
