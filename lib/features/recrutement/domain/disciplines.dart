import '../../../core/l10n/langue.dart';
import '../../../core/listes/normaliser.dart';

/// Référentiel commun à tous les établissements. Miroir de
/// `functions/src/recrutement/disciplines.json`, qui fait foi ; un test les
/// compare. L'identifiant « domaine.spécialité » ne change jamais.
class Discipline {
  final String id, fr, en, ar;
  final List<String> synonymes;
  const Discipline(this.id, this.fr, this.en, this.ar, this.synonymes);

  String get domaine => id.split('.').first;
  bool get estDomaine => !id.contains('.');
  String get nom =>
      switch (Langue.courante) { 'ar' => ar, 'en' => en, _ => fr };

  /// Retrouvée dans les trois langues, quelle que soit celle de l'écran.
  bool correspond(String saisie) {
    final mots = normaliser(saisie).split(' ').where((m) => m.isNotEmpty);
    final tout = normaliser([fr, en, ar, ...synonymes].join(' '));
    return mots.every(tout.contains);
  }
}

String nomDiscipline(String id) =>
    disciplines.where((d) => d.id == id).firstOrNull?.nom ?? id;

const disciplines = <Discipline>[
  Discipline('info', 'Informatique', 'Computer science', 'المعلوماتية',
      ['informatique', 'computing', 'حاسوب']),
  Discipline(
      'info.reseaux',
      'Réseaux et routage',
      'Networking and routing',
      'الشبكات والتوجيه',
      ['routage', 'cisco', 'telecom', 'tcp ip', 'routing', 'شبكات']),
  Discipline('info.dev', 'Programmation', 'Programming', 'البرمجة',
      ['developpement', 'algorithmique', 'java', 'python', 'coding']),
  Discipline(
      'info.web',
      'Développement web et mobile',
      'Web and mobile development',
      'تطوير الويب والجوال',
      ['html', 'javascript', 'flutter', 'android']),
  Discipline('info.bd', 'Bases de données', 'Databases', 'قواعد البيانات',
      ['sql', 'oracle', 'merise', 'data']),
  Discipline('info.systemes', 'Systèmes d\'exploitation', 'Operating systems',
      'أنظمة التشغيل', ['linux', 'windows server', 'unix']),
  Discipline(
      'info.securite',
      'Cybersécurité',
      'Cybersecurity',
      'الأمن السيبراني',
      ['securite informatique', 'cryptographie', 'security']),
  Discipline(
      'info.ia',
      'Intelligence artificielle et données',
      'Artificial intelligence and data',
      'الذكاء الاصطناعي والبيانات',
      ['machine learning', 'data science', 'ia', 'ai']),
  Discipline(
      'info.archi',
      'Architecture des ordinateurs',
      'Computer architecture',
      'معمارية الحاسوب',
      ['microprocesseur', 'assembleur']),
  Discipline(
      'maths', 'Mathématiques', 'Mathematics', 'الرياضيات', ['math', 'maths']),
  Discipline('maths.analyse', 'Analyse', 'Calculus', 'التحليل',
      ['integrales', 'calcul differentiel']),
  Discipline('maths.algebre', 'Algèbre', 'Algebra', 'الجبر',
      ['matrices', 'linear algebra']),
  Discipline(
      'maths.stats',
      'Probabilités et statistiques',
      'Probability and statistics',
      'الاحتمالات والإحصاء',
      ['probabilites', 'biostatistique', 'sondage']),
  Discipline('maths.recherche-op', 'Recherche opérationnelle',
      'Operations research', 'بحوث العمليات', ['optimisation', 'graphes']),
  Discipline('physique', 'Physique et chimie', 'Physics and chemistry',
      'الفيزياء والكيمياء', ['sciences physiques']),
  Discipline('physique.mecanique', 'Mécanique', 'Mechanics', 'الميكانيك',
      ['mecanique du point']),
  Discipline(
      'physique.electricite',
      'Électricité et électronique',
      'Electricity and electronics',
      'الكهرباء والإلكترونيات',
      ['electronique', 'automatique', 'electrotechnique']),
  Discipline('physique.optique', 'Optique et ondes', 'Optics and waves',
      'البصريات والأمواج', ['ondes']),
  Discipline('physique.chimie', 'Chimie', 'Chemistry', 'الكيمياء',
      ['chimie organique', 'chimie generale']),
  Discipline('gestion', 'Gestion', 'Management', 'التسيير',
      ['management', 'administration des affaires']),
  Discipline('gestion.compta', 'Comptabilité', 'Accounting', 'المحاسبة',
      ['comptabilite generale', 'audit', 'fiscalite', 'bilan']),
  Discipline('gestion.finance', 'Finance et banque', 'Finance and banking',
      'المالية والبنوك', ['banque', 'finance islamique']),
  Discipline('gestion.marketing', 'Marketing et commerce',
      'Marketing and commerce', 'التسويق والتجارة', ['commerce', 'vente']),
  Discipline('gestion.rh', 'Ressources humaines', 'Human resources',
      'الموارد البشرية', ['grh', 'recrutement']),
  Discipline(
      'gestion.logistique',
      'Logistique et transport',
      'Logistics and transport',
      'اللوجستيك والنقل',
      ['transport', 'supply chain']),
  Discipline('economie', 'Économie', 'Economics', 'الاقتصاد',
      ['sciences economiques']),
  Discipline('economie.micro', 'Microéconomie', 'Microeconomics',
      'الاقتصاد الجزئي', []),
  Discipline('economie.macro', 'Macroéconomie', 'Macroeconomics',
      'الاقتصاد الكلي', ['politique monetaire']),
  Discipline('economie.dev-eco', 'Économie du développement',
      'Development economics', 'اقتصاد التنمية', ['developpement']),
  Discipline('droit', 'Droit', 'Law', 'القانون', ['sciences juridiques']),
  Discipline('droit.public', 'Droit public', 'Public law', 'القانون العام',
      ['droit administratif', 'droit constitutionnel']),
  Discipline(
      'droit.prive',
      'Droit privé et des affaires',
      'Private and business law',
      'القانون الخاص وقانون الأعمال',
      ['droit civil', 'droit commercial', 'droit du travail']),
  Discipline('droit.musulman', 'Droit musulman', 'Islamic law',
      'الفقه الإسلامي', ['fiqh', 'charia', 'sharia']),
  Discipline('langues', 'Langues et communication',
      'Languages and communication', 'اللغات والتواصل', ['communication']),
  Discipline('langues.francais', 'Français', 'French', 'الفرنسية',
      ['techniques d\'expression']),
  Discipline('langues.anglais', 'Anglais', 'English', 'الإنجليزية',
      ['english for business', 'toefl']),
  Discipline('langues.arabe', 'Arabe', 'Arabic', 'العربية', ['langue arabe']),
  Discipline('langues.nationales', 'Langues nationales', 'National languages',
      'اللغات الوطنية', ['pulaar', 'soninke', 'wolof']),
  Discipline('langues.traduction', 'Traduction', 'Translation', 'الترجمة',
      ['interpretation']),
  Discipline('sante', 'Santé', 'Health', 'الصحة',
      ['medecine', 'sciences infirmieres']),
  Discipline('sante.medecine', 'Médecine', 'Medicine', 'الطب',
      ['anatomie', 'physiologie']),
  Discipline(
      'sante.pharmacie', 'Pharmacie', 'Pharmacy', 'الصيدلة', ['pharmacologie']),
  Discipline('sante.infirmier', 'Soins infirmiers', 'Nursing', 'التمريض',
      ['infirmier', 'sage-femme']),
  Discipline('sante.publique', 'Santé publique', 'Public health',
      'الصحة العمومية', ['epidemiologie']),
  Discipline('vie', 'Biologie et agronomie', 'Biology and agronomy',
      'الأحياء والزراعة', ['sciences de la vie', 'svt']),
  Discipline('vie.biologie', 'Biologie', 'Biology', 'علم الأحياء',
      ['genetique', 'microbiologie', 'biochimie']),
  Discipline('vie.agro', 'Agronomie et élevage', 'Agronomy and livestock',
      'الزراعة والتنمية الحيوانية', ['elevage', 'agriculture']),
  Discipline(
      'vie.halieutique',
      'Pêche et milieu marin',
      'Fisheries and marine studies',
      'الصيد والبيئة البحرية',
      ['peche', 'oceanographie']),
  Discipline('terre', 'Géosciences et environnement',
      'Earth sciences and environment', 'علوم الأرض والبيئة', ['geosciences']),
  Discipline('terre.geologie', 'Géologie et mines', 'Geology and mining',
      'الجيولوجيا والمعادن', ['mines', 'petrole', 'geotechnique']),
  Discipline('terre.environnement', 'Environnement et eau',
      'Environment and water', 'البيئة والمياه', ['hydrologie', 'eau']),
  Discipline('terre.geographie', 'Géographie et SIG', 'Geography and GIS',
      'الجغرافيا ونظم المعلومات الجغرافية', ['sig', 'cartographie', 'gis']),
  Discipline(
      'genie',
      'Génie civil et industriel',
      'Civil and industrial engineering',
      'الهندسة المدنية والصناعية',
      ['ingenierie', 'engineering']),
  Discipline('genie.civil', 'Génie civil', 'Civil engineering',
      'الهندسة المدنية', ['btp', 'beton', 'construction']),
  Discipline('genie.mecanique-ind', 'Génie mécanique', 'Mechanical engineering',
      'الهندسة الميكانيكية', ['maintenance', 'cao']),
  Discipline('genie.energie', 'Énergies renouvelables', 'Renewable energy',
      'الطاقات المتجددة', ['solaire', 'eolien', 'hydrogene']),
  Discipline(
      'lettres',
      'Lettres et sciences humaines',
      'Humanities and social sciences',
      'الآداب والعلوم الإنسانية',
      ['sciences humaines']),
  Discipline(
      'lettres.histoire', 'Histoire', 'History', 'التاريخ', ['archeologie']),
  Discipline('lettres.philosophie', 'Philosophie', 'Philosophy', 'الفلسفة',
      ['logique', 'ethique']),
  Discipline(
      'lettres.sociologie',
      'Sociologie et psychologie',
      'Sociology and psychology',
      'علم الاجتماع وعلم النفس',
      ['psychologie', 'anthropologie']),
  Discipline('lettres.islamiques', 'Études islamiques', 'Islamic studies',
      'الدراسات الإسلامية', ['tafsir', 'hadith', 'theologie']),
  Discipline('lettres.education', 'Sciences de l\'éducation',
      'Education sciences', 'علوم التربية', ['pedagogie', 'didactique']),
];
