/// Système de traduction centralisé pour UniTrack.
/// Utilisation: AppLocalizations.of(context).settings
/// ou directement: AppL10n.t(context, 'settings')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';

// ─── Provider pratique ────────────────────────────────────────────────────────
final l10nProvider = Provider<AppLocalizations>((ref) {
  final locale = ref.watch(localeProvider);
  return AppLocalizations(locale.languageCode);
});

// ─── Classe principale ────────────────────────────────────────────────────────
class AppLocalizations {
  final String lang;
  AppLocalizations(this.lang);

  String _t(String key) => _tr[lang]?[key] ?? _tr['fr']![key] ?? key;

  // ── Navigation / Général ──────────────────────────────────────────────────
  String get settings        => _t('settings');
  String get profil          => _t('profil');
  String get notifications   => _t('notifications');
  String get logout          => _t('logout');
  String get cancel          => _t('cancel');
  String get confirm         => _t('confirm');
  String get save            => _t('save');
  String get edit            => _t('edit');
  String get back            => _t('back');
  String get loading         => _t('loading');
  String get error           => _t('error');
  String get yes             => _t('yes');
  String get no              => _t('no');

  // ── Salutations ───────────────────────────────────────────────────────────
  String greeting(String prenom) {
    final h = DateTime.now().hour;
    final g = (h >= 18 || h < 6) ? _t('goodEvening') : _t('goodMorning');
    return '$g, $prenom !';
  }

  // ── Dashboard étudiant ────────────────────────────────────────────────────
  String get mySubjects      => _t('mySubjects');
  String get myAssignments   => _t('myAssignments');
  String get myGrades        => _t('myGrades');
  String get myAbsences      => _t('myAbsences');
  String get schedule        => _t('schedule');
  String get bulletin        => _t('bulletin');
  String get prediction      => _t('prediction');
  String get simulator       => _t('simulator');
  String get chat            => _t('chat');
  String get studentSpace    => _t('studentSpace');
  String get quickActions    => _t('quickActions');

  // ── Dashboard enseignant ──────────────────────────────────────────────────
  String get teacherSpace    => _t('teacherSpace');
  String get myActions       => _t('myActions');
  String get createCourse    => _t('createCourse');
  String get createAssignment => _t('createAssignment');
  String get enterGrades     => _t('enterGrades');
  String get absences        => _t('absences');
  String get gradeSubmissions => _t('gradeSubmissions');

  // ── Dashboard scolarité ───────────────────────────────────────────────────
  String get adminSpace      => _t('adminSpace');
  String get academicMgmt    => _t('academicMgmt');
  String get students        => _t('students');
  String get gradeConfig     => _t('gradeConfig');
  String get ectsCredits     => _t('ectsCredits');
  String get publishResults  => _t('publishResults');
  String get publishSchedule => _t('publishSchedule');
  String get statistics      => _t('statistics');

  // ── Profil ────────────────────────────────────────────────────────────────
  String get myProfile       => _t('myProfile');
  String get information     => _t('information');
  String get firstName       => _t('firstName');
  String get lastName        => _t('lastName');
  String get email           => _t('email');
  String get field           => _t('field');
  String get level           => _t('level');
  String get average         => _t('average');
  String get credits         => _t('credits');
  String get teacher         => _t('teacher');
  String get administration  => _t('administration');
  String get quickActionsSection => _t('quickActionsSection');
  String get downloadBulletin => _t('downloadBulletin');
  String get simulateResults => _t('simulateResults');
  String get appSettings     => _t('appSettings');
  String get disconnect      => _t('disconnect');
  String get disconnectConfirm => _t('disconnectConfirm');

  // ── Settings ──────────────────────────────────────────────────────────────
  String get appearance      => _t('appearance');
  String get darkMode        => _t('darkMode');
  String get darkModeOn      => _t('darkModeOn');
  String get darkModeOff     => _t('darkModeOff');
  String get language        => _t('language');
  String get notificationsSection => _t('notificationsSection');
  String get notifAssignments => _t('notifAssignments');
  String get notifGrades     => _t('notifGrades');
  String get notifMessages   => _t('notifMessages');
  String get about           => _t('about');
  String get version         => _t('version');
  String get builtWith       => _t('builtWith');

  // ── Notifications ────────────────────────────────────────────────────────
  String get markAllRead     => _t('markAllRead');
  String get noNotifications => _t('noNotifications');
  String get upToDate        => _t('upToDate');
  String get justNow         => _t('justNow');
  String minutesAgo(int m)   => _t('minutesAgo').replaceAll('%d', '$m');
  String hoursAgo(int h)     => _t('hoursAgo').replaceAll('%d', '$h');
  String daysAgo(int d)      => _t('daysAgo').replaceAll('%d', '$d');

  // ── Matières ─────────────────────────────────────────────────────────────
  String get courses         => _t('courses');
  String get coursesTab      => _t('coursesTab');
  String get gradesTab       => _t('gradesTab');
  String get infoTab         => _t('infoTab');
  String get coefficient     => _t('coefficient');
  String get semester        => _t('semester');

  // ── Devoirs ───────────────────────────────────────────────────────────────
  String get submitAssignment => _t('submitAssignment');
  String get instructions    => _t('instructions');
  String get yourAnswer      => _t('yourAnswer');
  String get attachFile      => _t('attachFile');
  String get deadline        => _t('deadline');
  String get submitted       => _t('submitted');
  String get pending         => _t('pending');

  // ── Notes ────────────────────────────────────────────────────────────────
  String get myGradesTitle   => _t('myGradesTitle');
  String get generalAverage  => _t('generalAverage');

  // ── Auth ─────────────────────────────────────────────────────────────────
  String get login           => _t('login');
  String get register        => _t('register');
  String get forgotPassword  => _t('forgotPassword');
  String get emailLabel      => _t('emailLabel');
  String get password        => _t('password');
  String get loginButton     => _t('loginButton');
  String get noAccount       => _t('noAccount');
  String get createAccount   => _t('createAccount');
  String get welcomeBack     => _t('welcomeBack');
  String get loginSubtitle   => _t('loginSubtitle');
}

// ─── Dictionnaire ─────────────────────────────────────────────────────────────
const _tr = <String, Map<String, String>>{
  'fr': {
    // Général
    'settings': 'Paramètres', 'profil': 'Profil',
    'notifications': 'Notifications', 'logout': 'Déconnexion',
    'cancel': 'Annuler', 'confirm': 'Confirmer', 'save': 'Enregistrer',
    'edit': 'Modifier', 'back': 'Retour', 'loading': 'Chargement…',
    'error': 'Erreur', 'yes': 'Oui', 'no': 'Non',

    // Salutations
    'goodMorning': 'Bonjour', 'goodEvening': 'Bonsoir',

    // Dashboard étudiant
    'mySubjects': 'Mes matières', 'myAssignments': 'Mes devoirs',
    'myGrades': 'Mes notes', 'myAbsences': 'Mes absences',
    'schedule': 'Emploi du temps', 'bulletin': 'Bulletin',
    'prediction': 'Prédiction IA', 'simulator': 'Simulateur',
    'chat': 'Chat', 'studentSpace': 'Espace étudiant',
    'quickActions': 'Actions rapides',

    // Dashboard enseignant
    'teacherSpace': 'Espace enseignant', 'myActions': 'Mes actions',
    'createCourse': 'Ajouter un cours', 'createAssignment': 'Créer un devoir',
    'enterGrades': 'Saisir les notes', 'absences': 'Absences',
    'gradeSubmissions': 'Corriger rendus',

    // Dashboard scolarité
    'adminSpace': 'Administration scolaire', 'academicMgmt': 'Gestion académique',
    'students': 'Étudiants', 'gradeConfig': 'Config calcul',
    'ectsCredits': 'Crédits ECTS', 'publishResults': 'Publier résultats',
    'publishSchedule': 'Publier EDT', 'statistics': 'Statistiques',

    // Profil
    'myProfile': 'Mon profil', 'information': 'Informations',
    'firstName': 'Prénom', 'lastName': 'Nom', 'email': 'Email',
    'field': 'Filière', 'level': 'Niveau', 'average': 'Moyenne',
    'credits': 'Crédits', 'teacher': 'Enseignant', 'administration': 'Administration',
    'quickActionsSection': 'Actions', 'downloadBulletin': 'Télécharger mon bulletin',
    'simulateResults': 'Simuler mes résultats', 'appSettings': "Paramètres de l'application",
    'disconnect': 'Se déconnecter', 'disconnectConfirm': 'Voulez-vous vraiment vous déconnecter ?',

    // Settings
    'appearance': 'Apparence', 'darkMode': 'Mode sombre',
    'darkModeOn': 'Activé', 'darkModeOff': 'Désactivé',
    'language': 'Langue', 'notificationsSection': 'Notifications',
    'notifAssignments': 'Nouveaux devoirs', 'notifGrades': 'Publication des notes',
    'notifMessages': 'Nouveaux messages', 'about': 'À propos',
    'version': 'Version', 'builtWith': 'Développé avec',

    // Notifications
    'markAllRead': 'Tout lire', 'noNotifications': 'Aucune notification',
    'upToDate': 'Vous êtes à jour !', 'justNow': "À l'instant",
    'minutesAgo': 'Il y a %d min', 'hoursAgo': 'Il y a %d h',
    'daysAgo': 'Il y a %d j',

    // Matières
    'courses': 'Mes matières', 'coursesTab': 'Cours',
    'gradesTab': 'Notes', 'infoTab': 'Infos',
    'coefficient': 'Coeff.', 'semester': 'Semestre',

    // Devoirs
    'submitAssignment': 'Rendre le devoir', 'instructions': 'Consigne',
    'yourAnswer': 'Votre réponse', 'attachFile': 'Joindre un fichier',
    'deadline': 'Date limite', 'submitted': 'Rendu', 'pending': 'En attente',

    // Notes
    'myGradesTitle': 'Mes notes', 'generalAverage': 'Moyenne générale',

    // Auth
    'login': 'Connexion', 'register': "S'inscrire",
    'forgotPassword': 'Mot de passe oublié', 'emailLabel': 'Adresse e-mail',
    'password': 'Mot de passe', 'loginButton': 'Se connecter',
    'noAccount': "Pas encore de compte ?", 'createAccount': 'Créer un compte',
    'welcomeBack': 'Bon retour !', 'loginSubtitle': 'Connectez-vous à votre espace',
  },

  'ar': {
    // Général
    'settings': 'الإعدادات', 'profil': 'الملف الشخصي',
    'notifications': 'الإشعارات', 'logout': 'تسجيل الخروج',
    'cancel': 'إلغاء', 'confirm': 'تأكيد', 'save': 'حفظ',
    'edit': 'تعديل', 'back': 'رجوع', 'loading': 'جارٍ التحميل…',
    'error': 'خطأ', 'yes': 'نعم', 'no': 'لا',

    // Salutations
    'goodMorning': 'صباح الخير', 'goodEvening': 'مساء الخير',

    // Dashboard étudiant
    'mySubjects': 'موادي', 'myAssignments': 'واجباتي',
    'myGrades': 'نتائجي', 'myAbsences': 'غياباتي',
    'schedule': 'جدول المواعيد', 'bulletin': 'كشف النقاط',
    'prediction': 'توقع بالذكاء الاصطناعي', 'simulator': 'المحاكي',
    'chat': 'المحادثة', 'studentSpace': 'فضاء الطالب',
    'quickActions': 'الإجراءات السريعة',

    // Dashboard enseignant
    'teacherSpace': 'فضاء الأستاذ', 'myActions': 'إجراءاتي',
    'createCourse': 'إضافة درس', 'createAssignment': 'إنشاء واجب',
    'enterGrades': 'إدخال النقاط', 'absences': 'الغيابات',
    'gradeSubmissions': 'تصحيح الأعمال',

    // Dashboard scolarité
    'adminSpace': 'الإدارة الأكاديمية', 'academicMgmt': 'الإدارة الأكاديمية',
    'students': 'الطلاب', 'gradeConfig': 'إعداد الحساب',
    'ectsCredits': 'رصيد ECTS', 'publishResults': 'نشر النتائج',
    'publishSchedule': 'نشر الجدول', 'statistics': 'الإحصائيات',

    // Profil
    'myProfile': 'ملفي الشخصي', 'information': 'المعلومات',
    'firstName': 'الاسم الأول', 'lastName': 'اللقب', 'email': 'البريد الإلكتروني',
    'field': 'التخصص', 'level': 'المستوى', 'average': 'المعدل',
    'credits': 'الرصيد', 'teacher': 'أستاذ', 'administration': 'الإدارة',
    'quickActionsSection': 'الإجراءات', 'downloadBulletin': 'تحميل كشف النقاط',
    'simulateResults': 'محاكاة نتائجي', 'appSettings': 'إعدادات التطبيق',
    'disconnect': 'تسجيل الخروج', 'disconnectConfirm': 'هل تريد تسجيل الخروج فعلاً؟',

    // Settings
    'appearance': 'المظهر', 'darkMode': 'الوضع الداكن',
    'darkModeOn': 'مفعّل', 'darkModeOff': 'معطّل',
    'language': 'اللغة', 'notificationsSection': 'الإشعارات',
    'notifAssignments': 'واجبات جديدة', 'notifGrades': 'نشر النتائج',
    'notifMessages': 'رسائل جديدة', 'about': 'حول التطبيق',
    'version': 'الإصدار', 'builtWith': 'تطوير باستخدام',

    // Notifications
    'markAllRead': 'قراءة الكل', 'noNotifications': 'لا توجد إشعارات',
    'upToDate': 'أنت على اطلاع!', 'justNow': 'الآن',
    'minutesAgo': 'منذ %d دقيقة', 'hoursAgo': 'منذ %d ساعة',
    'daysAgo': 'منذ %d يوم',

    // Matières
    'courses': 'موادي', 'coursesTab': 'الدروس',
    'gradesTab': 'النقاط', 'infoTab': 'معلومات',
    'coefficient': 'المعامل', 'semester': 'الفصل',

    // Devoirs
    'submitAssignment': 'تسليم الواجب', 'instructions': 'التعليمات',
    'yourAnswer': 'إجابتك', 'attachFile': 'إرفاق ملف',
    'deadline': 'آخر أجل', 'submitted': 'تم التسليم', 'pending': 'قيد الانتظار',

    // Notes
    'myGradesTitle': 'نقاطي', 'generalAverage': 'المعدل العام',

    // Auth
    'login': 'الدخول', 'register': 'إنشاء حساب',
    'forgotPassword': 'نسيت كلمة المرور', 'emailLabel': 'البريد الإلكتروني',
    'password': 'كلمة المرور', 'loginButton': 'تسجيل الدخول',
    'noAccount': 'ليس لديك حساب؟', 'createAccount': 'إنشاء حساب',
    'welcomeBack': 'مرحباً بعودتك!', 'loginSubtitle': 'سجّل الدخول إلى حسابك',
  },

  'en': {
    // General
    'settings': 'Settings', 'profil': 'Profile',
    'notifications': 'Notifications', 'logout': 'Logout',
    'cancel': 'Cancel', 'confirm': 'Confirm', 'save': 'Save',
    'edit': 'Edit', 'back': 'Back', 'loading': 'Loading…',
    'error': 'Error', 'yes': 'Yes', 'no': 'No',

    // Greetings
    'goodMorning': 'Good morning', 'goodEvening': 'Good evening',

    // Student dashboard
    'mySubjects': 'My subjects', 'myAssignments': 'My assignments',
    'myGrades': 'My grades', 'myAbsences': 'My absences',
    'schedule': 'Schedule', 'bulletin': 'Report card',
    'prediction': 'AI Prediction', 'simulator': 'Simulator',
    'chat': 'Chat', 'studentSpace': 'Student space',
    'quickActions': 'Quick actions',

    // Teacher dashboard
    'teacherSpace': 'Teacher space', 'myActions': 'My actions',
    'createCourse': 'Add a course', 'createAssignment': 'Create assignment',
    'enterGrades': 'Enter grades', 'absences': 'Absences',
    'gradeSubmissions': 'Grade submissions',

    // Admin dashboard
    'adminSpace': 'Academic administration', 'academicMgmt': 'Academic management',
    'students': 'Students', 'gradeConfig': 'Grade config',
    'ectsCredits': 'ECTS Credits', 'publishResults': 'Publish results',
    'publishSchedule': 'Publish schedule', 'statistics': 'Statistics',

    // Profile
    'myProfile': 'My profile', 'information': 'Information',
    'firstName': 'First name', 'lastName': 'Last name', 'email': 'Email',
    'field': 'Field', 'level': 'Level', 'average': 'Average',
    'credits': 'Credits', 'teacher': 'Teacher', 'administration': 'Administration',
    'quickActionsSection': 'Actions', 'downloadBulletin': 'Download report card',
    'simulateResults': 'Simulate my results', 'appSettings': 'App settings',
    'disconnect': 'Sign out', 'disconnectConfirm': 'Do you really want to sign out?',

    // Settings
    'appearance': 'Appearance', 'darkMode': 'Dark mode',
    'darkModeOn': 'Enabled', 'darkModeOff': 'Disabled',
    'language': 'Language', 'notificationsSection': 'Notifications',
    'notifAssignments': 'New assignments', 'notifGrades': 'Grade publications',
    'notifMessages': 'New messages', 'about': 'About',
    'version': 'Version', 'builtWith': 'Built with',

    // Notifications
    'markAllRead': 'Mark all read', 'noNotifications': 'No notifications',
    'upToDate': 'You are up to date!', 'justNow': 'Just now',
    'minutesAgo': '%d min ago', 'hoursAgo': '%d h ago',
    'daysAgo': '%d days ago',

    // Subjects
    'courses': 'My subjects', 'coursesTab': 'Courses',
    'gradesTab': 'Grades', 'infoTab': 'Info',
    'coefficient': 'Coeff.', 'semester': 'Semester',

    // Assignments
    'submitAssignment': 'Submit assignment', 'instructions': 'Instructions',
    'yourAnswer': 'Your answer', 'attachFile': 'Attach file',
    'deadline': 'Deadline', 'submitted': 'Submitted', 'pending': 'Pending',

    // Grades
    'myGradesTitle': 'My grades', 'generalAverage': 'General average',

    // Auth
    'login': 'Login', 'register': 'Register',
    'forgotPassword': 'Forgot password', 'emailLabel': 'Email address',
    'password': 'Password', 'loginButton': 'Sign in',
    'noAccount': 'No account yet?', 'createAccount': 'Create account',
    'welcomeBack': 'Welcome back!', 'loginSubtitle': 'Sign in to your space',
  },
};
