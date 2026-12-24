import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show Uint8List;

import '../models/absence_model.dart';
import '../models/config_calcul_model.dart';
import '../models/cours_model.dart';
import '../models/devoir_model.dart';
import '../models/edt_model.dart';
import '../models/etablissement_model.dart';
import '../models/fiche.dart';
import '../models/matiere_model.dart';
import '../models/message_model.dart';
import '../models/module_model.dart';
import '../models/note_model.dart';
import '../models/parse.dart';
import '../models/promo.dart';
import '../models/rendu_model.dart';
import '../models/resultat_model.dart';
import '../models/salle_chat_model.dart';
import '../models/seance.dart';
import '../models/user_model.dart';

/// Issue d'une écriture : confirmée par le serveur, ou gardée sur l'appareil
/// en attendant le retour du réseau.
enum Ecriture { confirmee, enAttente }

/// Hors connexion, Firestore conserve l'écriture mais son `Future` ne se
/// termine jamais. Sans délai, l'interface resterait bloquée sur un chargement.
Future<Ecriture> ecrire(
  Future<void> operation, {
  Duration delai = const Duration(seconds: 6),
}) async {
  try {
    await operation.timeout(delai);
    return Ecriture.confirmee;
  } on TimeoutException {
    return Ecriture.enAttente;
  }
}

/// Accès aux données partagées par Android et iOS.
class UniTrackRepository {
  final FirebaseFirestore _db;
  final FirebaseStorage Function() _storage;

  /// Établissement ouvert. Chaque lecture et chaque écriture passe par lui :
  /// un envoi gardé hors connexion garde donc son établissement d'origine.
  final String institutionId;

  /// Promotion et classes du membre, exigées par les règles dans les requêtes.
  final List<String> cibles;

  /// Campus d'une délégation limitée.
  final List<String> campus;

  UniTrackRepository(this._db, this._storage,
      {required this.institutionId,
      this.cibles = const [],
      this.campus = const []});

  /// Au-delà, l'écran demande de choisir une promotion.
  static const limiteDossiers = 1000;

  static const tailleMaxFichier = 20 * 1024 * 1024;

  CollectionReference<Map<String, dynamic>> _col(String nom) {
    if (institutionId.isEmpty) throw StateError('Aucun établissement ouvert');
    return _db.collection('institutions/$institutionId/$nom');
  }

  /// Une délégation limitée à des campus ne peut lire que les siens.
  Query<Map<String, dynamic>> _campus(Query<Map<String, dynamic>> q) =>
      campus.isEmpty ? q : q.where('campusId', whereIn: campus);

  // ── Établissement ──────────────────────────────────────────────────────────

  Stream<List<Filiere>> filieres() => _liste(_col('filieres'), Filiere.fromMap)
      .map((l) => l..sort((a, b) => a.code.compareTo(b.code)));

  Stream<List<Structure>> structures() =>
      _liste(_col('structures'), Structure.fromMap)
          .map((l) => l..sort((a, b) => a.nom.compareTo(b.nom)));

  static Stream<List<T>> _liste<T>(
    Query<Map<String, dynamic>> requete,
    T Function(Map<String, dynamic>, String) lire,
  ) =>
      requete.snapshots().map(
            (s) => [for (final d in s.docs) lire(d.data(), d.id)],
          );

  /// Dossiers administratifs, écrits par le serveur seulement. [parCampus] :
  /// la collection porte un campus et la délégation peut s'y limiter.
  Stream<List<Fiche>> dossiers(String collection,
      {Map<String, Object> egal = const {}, bool parCampus = false}) {
    Query<Map<String, dynamic>> q = _col(collection);
    for (final e in egal.entries) {
      q = q.where(e.key, isEqualTo: e.value);
    }
    if (parCampus) q = _campus(q);
    return _liste(q.limit(limiteDossiers), (m, id) => Fiche(id, m));
  }

  Stream<Fiche?> dossier(String chemin) => _col(chemin.split('/').first)
      .firestore
      .doc('institutions/$institutionId/$chemin')
      .snapshots()
      .map((d) => d.data() == null ? null : Fiche(d.id, d.data()!));

  // ── Utilisateurs ───────────────────────────────────────────────────────────

  UserModel _membre(Map<String, dynamic> m, String id) =>
      UserModel.fromMap(m, uid: id, institutionId: institutionId);

  static List<UserModel> _presents(List<UserModel> l) => _parNom([
        for (final u in l)
          if (const {'actif', 'enAttente', 'suspendu'}.contains(u.statut)) u,
      ]);

  Stream<List<UserModel>> etudiants() => _liste(
        _campus(_col('members').where('roles', arrayContains: 'etudiant')),
        _membre,
      ).map(_presents);

  Stream<List<UserModel>> etudiantsDe(Promo promo) => _liste(
        _campus(_col('members')
            .where('roles', arrayContains: 'etudiant')
            .where('promoId', isEqualTo: promo.id)),
        _membre,
      ).map((l) => _presents(l).where((u) => u.compteValide).toList());

  Stream<List<UserModel>> personnel() => _liste(
        _campus(_col('members').where('roles', arrayContainsAny: const [
          'enseignant',
          'scolarite',
          'administrateur',
          'direction',
          'pedagogie',
          'finances',
        ])),
        _membre,
      ).map(_presents);

  static List<UserModel> _parNom(List<UserModel> l) => l
    ..sort((a, b) => '${a.nom} ${a.prenom}'
        .toLowerCase()
        .compareTo('${b.nom} ${b.prenom}'.toLowerCase()));

  // ── Modules et matières ────────────────────────────────────────────────────

  Stream<List<ModuleModel>> modules(Promo promo) => _liste(
        _col('modules')
            .where('filiere', isEqualTo: promo.filiere)
            .where('niveau', isEqualTo: promo.niveau),
        ModuleModel.fromMap,
      ).map((l) => l..sort((a, b) => a.nom.compareTo(b.nom)));

  Stream<List<MatiereModel>> matieresDe(Promo promo) =>
      _matieres(_col('matieres').where('promoId', isEqualTo: promo.id));

  Stream<List<MatiereModel>> matieresEnseignant(String uid) =>
      _matieres(_col('matieres').where('enseignantId', isEqualTo: uid));

  Stream<List<MatiereModel>> toutesLesMatieres() => _matieres(_col('matieres'));

  Stream<List<MatiereModel>> _matieres(Query<Map<String, dynamic>> q) =>
      _liste(q, MatiereModel.fromMap).map((l) =>
          l.where((m) => m.estActive).toList()
            ..sort((a, b) => a.nom.compareTo(b.nom)));

  Future<void> enregistrerModule(ModuleModel module) => module.id.isEmpty
      ? _col('modules').add(module.toMap())
      : _col('modules')
          .doc(module.id)
          .set(module.toMap(), SetOptions(merge: true));

  Future<void> enregistrerMatiere(MatiereModel matiere) => matiere.id.isEmpty
      ? _col('matieres').add(matiere.toMap())
      : _col('matieres')
          .doc(matiere.id)
          .set(matiere.toMap(), SetOptions(merge: true));

  // ── Cours ──────────────────────────────────────────────────────────────────

  /// Une requête « l'une de ces valeurs » doit en avoir au moins une.
  Stream<List<T>> _pourMoi<T>(Stream<List<T>> Function() lire) =>
      cibles.isEmpty ? Stream.value(<T>[]) : lire();

  Stream<List<CoursModel>> coursPublies(String matiereId) =>
      _pourMoi(() => _liste(
            _col('cours')
                .where('matiereId', isEqualTo: matiereId)
                .where('statut', isEqualTo: StatutCours.publie.name)
                .where('cible', whereIn: cibles),
            CoursModel.fromMap,
          ).map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt))));

  Stream<List<CoursModel>> coursEnseignant(String uid) => _liste(
          _col('cours').where('enseignantId', isEqualTo: uid),
          CoursModel.fromMap)
      .map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Future<void> creerCours(CoursModel cours) => _col('cours').add(cours.toMap());

  Future<void> publierCours(String id) =>
      _col('cours').doc(id).update({'statut': StatutCours.publie.name});

  // ── Devoirs et rendus ──────────────────────────────────────────────────────

  /// Devoirs de la promotion et des classes rejointes.
  Stream<List<DevoirModel>> mesDevoirs() => _pourMoi(() => _liste(
          _col('devoirs').where('cible', whereIn: cibles), DevoirModel.fromMap)
      .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline))));

  Stream<List<DevoirModel>> devoirsEnseignant(String uid) => _liste(
          _col('devoirs').where('enseignantId', isEqualTo: uid),
          DevoirModel.fromMap)
      .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline)));

  Future<void> creerDevoir(DevoirModel devoir) =>
      _col('devoirs').add(devoir.toMap());

  /// Suit aussi les métadonnées : un rendu passe de « en attente » à « reçu »
  /// quand le serveur le confirme.
  static Stream<List<RenduModel>> _rendus(Query<Map<String, dynamic>> q) =>
      q.snapshots(includeMetadataChanges: true).map((s) => [
            for (final d in s.docs)
              RenduModel.fromMap(d.data(), d.id,
                  enAttente: d.metadata.hasPendingWrites),
          ]);

  Stream<List<RenduModel>> rendusEtudiant(String uid) =>
      _rendus(_col('rendus').where('etudiantId', isEqualTo: uid));

  Stream<List<RenduModel>> rendusEnseignant(String uid) =>
      _rendus(_col('rendus').where('enseignantId', isEqualTo: uid)).map((l) => l
        ..sort((a, b) => (b.rendusAt ?? dateInconnue)
            .compareTo(a.rendusAt ?? dateInconnue)));

  /// L'identifiant est déterministe : un double envoi ne crée pas de doublon.
  static String idRendu(String devoirId, String uid) => '${devoirId}_$uid';

  /// L'heure de réception est fixée par le serveur, y compris quand le rendu
  /// part plus tard, au retour du réseau. [RenduModel.deposeLocalAt] garde
  /// l'heure de l'appareil à titre indicatif.
  ///
  /// La version remplacée est copiée dans l'historique avec le même envoi.
  Future<void> soumettreRendu(RenduModel rendu, {RenduModel? remplace}) {
    final ref = _col('rendus').doc(idRendu(rendu.devoirId, rendu.etudiantId));
    final lot = _db.batch();
    if (remplace != null) _versionner(lot, ref, remplace);
    lot.set(ref, {
      ...rendu.toMap(),
      'rendusAt': FieldValue.serverTimestamp(),
      'horodatage': 'serveur',
    });
    return lot.commit();
  }

  /// Copie fidèle, numérotée par les heures de réception et de correction : un
  /// même dépôt retourné deux fois donne deux copies. Une version encore en
  /// attente du réseau n'a pas d'heure : elle n'a jamais été reçue.
  static void _versionner(WriteBatch lot,
      DocumentReference<Map<String, dynamic>> ref, RenduModel r) {
    final recu = r.rendusAt;
    if (recu == null || r.enAttente) return;
    final id = '${recu.microsecondsSinceEpoch}'
        '_${r.corrigeAt?.microsecondsSinceEpoch ?? 0}';
    lot.set(ref.collection('versions').doc(id), {
      if (r.texte != null) 'texte': r.texte,
      if (r.fichier != null) 'fichier': r.fichier,
      if (r.note != null) 'note': r.note,
      if (r.feedback != null) 'feedback': r.feedback,
      'statut': r.statut.name,
      'rendusAt': Timestamp.fromDate(recu),
    });
  }

  Stream<List<Fiche>> versionsRendu(String id) => _liste(
          _col('rendus').doc(id).collection('versions'), (m, v) => Fiche(v, m))
      .map((l) => l..sort((a, b) => b.id.compareTo(a.id)));

  // ── Correction ─────────────────────────────────────────────────────────────

  DocumentReference<Map<String, dynamic>> _brouillon(String id) =>
      _col('rendus').doc(id).collection('prive').doc('brouillon');

  /// Brouillon de correction, lu par l'enseignant seulement.
  Future<Fiche?> brouillon(String id) async {
    final d = await _brouillon(id).get();
    return d.data() == null ? null : Fiche(d.id, d.data()!);
  }

  Future<void> garderBrouillon(String id, Map<String, Object?> valeurs) =>
      _brouillon(id).set({...valeurs, 'le': FieldValue.serverTimestamp()});

  /// Rend le travail à l'étudiant, sans note, pour une nouvelle version.
  Future<void> retournerRendu(RenduModel rendu, String feedback) {
    final ref = _col('rendus').doc(rendu.id);
    final lot = _db.batch();
    _versionner(lot, ref, rendu);
    lot.update(ref, {
      'note': FieldValue.delete(),
      'criteres': FieldValue.delete(),
      'feedback': feedback,
      'statut': StatutRendu.aReprendre.name,
      'corrigeAt': FieldValue.serverTimestamp(),
    });
    return lot.commit();
  }

  Future<void> corrigerRendu(String id, double note, String feedback,
          {List<double> criteres = const []}) =>
      _col('rendus').doc(id).update({
        'note': note,
        'feedback': feedback,
        if (criteres.isNotEmpty) 'criteres': criteres,
        'statut': StatutRendu.corrige.name,
        'corrigeAt': FieldValue.serverTimestamp(),
      });

  // ── Notes ──────────────────────────────────────────────────────────────────

  Stream<List<NoteModel>> notesEtudiant(String uid) => _liste(
      _col('notes').where('etudiantId', isEqualTo: uid), NoteModel.fromMap);

  Stream<List<NoteModel>> notesMatiere(String matiereId) => _liste(
      _col('notes').where('matiereId', isEqualTo: matiereId),
      NoteModel.fromMap);

  /// Enregistre une colonne de notes ([champ] : `td`, `tp` ou `examen`) pour
  /// l'année [annee]. Une valeur `null` efface la note.
  ///
  /// [reprises] contient les anciennes notes sans année retenues pour [annee] :
  /// leurs autres composantes sont recopiées, pour que la nouvelle note soit
  /// complète. L'ancien document n'est pas modifié.
  Future<void> enregistrerNotes(
    String matiereId,
    String champ,
    Map<String, double?> parEtudiant, {
    required String annee,
    Map<String, NoteModel> reprises = const {},
  }) {
    assert(const {'td', 'tp', 'examen'}.contains(champ));
    final lot = _db.batch();
    parEtudiant.forEach((uid, note) {
      final ancienne = reprises[uid];
      lot.set(
        _col('notes').doc(NoteModel.idDoc(matiereId, uid, annee)),
        {
          'etudiantId': uid,
          'matiereId': matiereId,
          'anneeUniv': annee,
          if (ancienne?.td != null) 'td': ancienne!.td,
          if (ancienne?.tp != null) 'tp': ancienne!.tp,
          if (ancienne?.examen != null) 'examen': ancienne!.examen,
          champ: note ?? FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
    return lot.commit();
  }

  // ── Absences ───────────────────────────────────────────────────────────────

  Stream<List<AbsenceModel>> absencesEtudiant(String uid) => _liste(
      _col('absences').where('etudiantId', isEqualTo: uid),
      AbsenceModel.fromMap);

  Stream<List<AbsenceModel>> absencesMatiere(String matiereId) => _liste(
      _col('absences').where('matiereId', isEqualTo: matiereId),
      AbsenceModel.fromMap);

  static String idAbsence(String matiereId, DateTime date, String uid) {
    String d(int n) => n.toString().padLeft(2, '0');
    return '${matiereId}_${date.year}${d(date.month)}${d(date.day)}'
        '${d(date.hour)}${d(date.minute)}_$uid';
  }

  /// Enregistre l'appel complet d'une séance. [absents] associe chaque absent
  /// à « justifiée » ; les absences de [dejaSaisis] décochées sont retirées.
  Future<void> enregistrerAbsences({
    required String matiereId,
    required DateTime date,
    required Map<String, bool> absents,
    required Set<String> dejaSaisis,
  }) {
    final lot = _db.batch();
    absents.forEach((uid, justifiee) {
      lot.set(
        _col('absences').doc(idAbsence(matiereId, date, uid)),
        AbsenceModel(
          id: '',
          etudiantId: uid,
          matiereId: matiereId,
          date: date,
          justifiee: justifiee,
        ).toMap(),
      );
    });
    for (final uid in dejaSaisis.difference(absents.keys.toSet())) {
      lot.delete(_col('absences').doc(idAbsence(matiereId, date, uid)));
    }
    return lot.commit();
  }

  // ── Emploi du temps ────────────────────────────────────────────────────────

  Stream<EdtModel?> edt(Promo promo) =>
      _col('edt').doc(promo.id).snapshots().map(
            (d) => d.data() == null ? null : EdtModel.fromMap(d.data()!, d.id),
          );

  Stream<List<EdtModel>> tousLesEdt() => _liste(
      _col('edt').where('estActuelle', isEqualTo: true), EdtModel.fromMap);

  Future<void> publierEdt(Promo promo, Semaine semaine) {
    final maintenant = DateTime.now();
    return _col('edt').doc(promo.id).set({
      'filiere': promo.filiere,
      'niveau': promo.niveau,
      'semaineDu': Timestamp.fromDate(SemaineType.lundiDe(maintenant)),
      'version': FieldValue.increment(1),
      'estActuelle': true,
      'creneaux': SemaineType.versCreneaux(semaine),
      'publieAt': Timestamp.fromDate(maintenant),
    }, SetOptions(merge: true));
  }

  // ── Configuration et résultats ─────────────────────────────────────────────

  DocumentReference<Map<String, dynamic>> get _config =>
      _col('config_calcul').doc('defaut');

  Stream<ConfigCalculModel> configCalcul() => _config
      .snapshots()
      .map((d) => ConfigCalculModel.fromMap(d.data() ?? const {}));

  Future<void> enregistrerConfig(Map<String, dynamic> champs) =>
      _config.set(champs, SetOptions(merge: true));

  Stream<List<ResultatModel>> resultatsEtudiant(String uid) => _liste(
        _col('resultats')
            .where('etudiantId', isEqualTo: uid)
            .where('publie', isEqualTo: true),
        ResultatModel.fromMap,
      ).map((l) => l
        ..sort((a, b) => '${b.anneeUniv}${b.semestre}'
            .compareTo('${a.anneeUniv}${a.semestre}')));

  /// Résultats publiés d'un semestre pour une année, toutes promotions.
  Future<List<ResultatModel>> resultatsPublies(
      String annee, String semestre) async {
    final s = await _col('resultats')
        .where('anneeUniv', isEqualTo: annee)
        .where('semestre', isEqualTo: semestre)
        .where('publie', isEqualTo: true)
        .get();
    return [for (final d in s.docs) ResultatModel.fromMap(d.data(), d.id)];
  }

  /// Notes et absences de plusieurs matières, pour le calcul des résultats.
  Future<(List<NoteModel>, List<AbsenceModel>)> notesEtAbsences(
      List<String> matiereIds) async {
    final notes = <NoteModel>[];
    final absences = <AbsenceModel>[];
    for (var i = 0; i < matiereIds.length; i += 30) {
      final ids = matiereIds.skip(i).take(30).toList();
      final (n, a) = await (
        _col('notes').where('matiereId', whereIn: ids).get(),
        _col('absences').where('matiereId', whereIn: ids).get(),
      ).wait;
      notes.addAll(n.docs.map((d) => NoteModel.fromMap(d.data(), d.id)));
      absences.addAll(a.docs.map((d) => AbsenceModel.fromMap(d.data(), d.id)));
    }
    return (notes, absences);
  }

  // ── Messagerie ─────────────────────────────────────────────────────────────

  Stream<List<SalleChatModel>> salles(Promo promo) => _liste(
        _col('salles')
            .where('filiere', isEqualTo: promo.filiere)
            .where('niveau', isEqualTo: promo.niveau),
        SalleChatModel.fromMap,
      );

  /// Crée la salle à sa première ouverture. Sans effet si elle existe déjà.
  Future<void> ouvrirSalle(SalleChatModel salle) async {
    final ref = _col('salles').doc(salle.id);
    if (!(await ref.get()).exists) await ref.set(salle.toMap());
  }

  Future<void> creerGroupe(String nom, Promo promo, String uid) =>
      _col('salles').add(
        SalleChatModel(
          id: '',
          nom: nom,
          type: TypeSalle.groupeRevision,
          niveau: promo.niveau,
          filiere: promo.filiere,
          membres: [uid],
          accesNiveauxRequis: const [],
        ).toMap(),
      );

  Stream<List<MessageModel>> messages(String salleId) => _liste(
        _col('salles')
            .doc(salleId)
            .collection('messages')
            .orderBy('envoieAt', descending: true)
            .limit(200),
        MessageModel.fromMap,
      );

  Future<void> envoyerMessage(MessageModel message) {
    final salle = _col('salles').doc(message.salleId);
    final lot = _db.batch()
      ..set(salle.collection('messages').doc(), message.toMap())
      ..update(salle, {
        'dernierMessage':
            message.texte ?? '📎 ${message.fichier?['nom'] ?? 'Fichier'}',
        'dernierMessageAt': Timestamp.fromDate(message.envoieAt),
        'dernierAuteurId': message.auteurId,
      });
    return lot.commit();
  }

  // ── État de lecture, partagé entre les appareils ───────────────────────────

  DocumentReference<Map<String, dynamic>> _prive(String uid, String doc) =>
      _col('members').doc(uid).collection('prive').doc(doc);

  Stream<Set<String>> notificationsLues(String uid) =>
      _prive(uid, 'notifications')
          .snapshots()
          .map((d) => lireTextes(d.data()?['lues']).toSet());

  Future<void> marquerLues(String uid, Iterable<String> ids) =>
      _prive(uid, 'notifications').set(
        {'lues': FieldValue.arrayUnion(ids.toList())},
        SetOptions(merge: true),
      );

  Stream<Map<String, DateTime>> sallesLues(String uid) =>
      _prive(uid, 'salles').snapshots().map((d) => {
            for (final e in (d.data() ?? const {}).entries)
              e.key: lireDate(e.value) ?? dateInconnue,
          });

  Future<void> marquerSalleLue(String uid, String salleId) =>
      _prive(uid, 'salles')
          .set({salleId: Timestamp.now()}, SetOptions(merge: true));

  /// Contenus adressés à une classe. Seuls les cours publiés : un brouillon
  /// n'est lu que par son auteur.
  Stream<List<CoursModel>> coursClasse(String classeId) => _liste(
          _col('cours')
              .where('cible', isEqualTo: 'classe_$classeId')
              .where('statut', isEqualTo: StatutCours.publie.name),
          CoursModel.fromMap)
      .map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Stream<List<DevoirModel>> devoirsClasse(String classeId) => _liste(
          _col('devoirs').where('cible', isEqualTo: 'classe_$classeId'),
          DevoirModel.fromMap)
      .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline)));

  // ── Classes ────────────────────────────────────────────────────────────────

  /// Classes d'un enseignant, ou toutes pour qui les gère.
  Stream<List<Fiche>> classes({String enseignant = ''}) => _liste(
      enseignant.isEmpty
          ? _col('classes').limit(limiteDossiers)
          : _col('classes').where('enseignants', arrayContains: enseignant),
      (m, id) => Fiche(id, m)).map((l) => l
    ..sort((a, b) =>
        a.texte('nom').toLowerCase().compareTo(b.texte('nom').toLowerCase())));

  CollectionReference<Map<String, dynamic>> _annonces(String classeId) =>
      _col('classes').doc(classeId).collection('annonces');

  /// [jusqua] : un étudiant ne lit que ce qui est déjà publié. Les règles
  /// exigent que la requête le dise.
  Stream<List<Fiche>> annonces(String classeId, {DateTime? jusqua}) {
    Query<Map<String, dynamic>> q = _annonces(classeId);
    if (jusqua != null) {
      q = q.where('publieLe', isLessThanOrEqualTo: Timestamp.fromDate(jusqua));
    }
    return _liste(q.orderBy('publieLe', descending: true).limit(200),
        (m, id) => Fiche(id, m));
  }

  Future<void> publierAnnonce(String classeId,
          {required String texte,
          required String auteurId,
          required String auteurNom,
          required DateTime? publieLe,
          required bool commentaires,
          required bool epingle}) =>
      _annonces(classeId).add({
        'texte': texte,
        'auteurId': auteurId,
        'auteurNom': auteurNom,
        'publieLe': publieLe == null
            ? FieldValue.serverTimestamp()
            : Timestamp.fromDate(publieLe),
        'commentaires': commentaires,
        'epingle': epingle,
        'creeLe': FieldValue.serverTimestamp(),
      });

  Future<void> modifierAnnonce(
          String classeId, String id, Map<String, Object?> champs) =>
      _annonces(classeId).doc(id).update(champs);

  Future<void> retirerAnnonce(String classeId, String id) =>
      _annonces(classeId).doc(id).delete();

  /// [moderation] : l'enseignant voit aussi les commentaires masqués.
  Stream<List<Fiche>> commentaires(String classeId, String annonceId,
      {required bool moderation}) {
    Query<Map<String, dynamic>> q =
        _annonces(classeId).doc(annonceId).collection('commentaires');
    if (!moderation) q = q.where('masque', isEqualTo: false);
    return _liste(q.limit(300), (m, id) => Fiche(id, m)).map((l) => l
      ..sort((a, b) => (a.date('le') ?? DateTime(9999))
          .compareTo(b.date('le') ?? DateTime(9999))));
  }

  Future<void> commenter(String classeId, String annonceId,
          {required String texte,
          required String auteurId,
          required String auteurNom}) =>
      _annonces(classeId).doc(annonceId).collection('commentaires').add({
        'texte': texte,
        'auteurId': auteurId,
        'auteurNom': auteurNom,
        'le': FieldValue.serverTimestamp(),
        'masque': false,
      });

  Future<void> masquerCommentaire(
          String classeId, String annonceId, String id, bool masque) =>
      _annonces(classeId)
          .doc(annonceId)
          .collection('commentaires')
          .doc(id)
          .update({'masque': masque});

  Stream<List<Fiche>> participants(String classeId) => _liste(
      _col('classes').doc(classeId).collection('participants'),
      (m, id) => Fiche(id, m)).map((l) => l
    ..sort((a, b) =>
        a.texte('nom').toLowerCase().compareTo(b.texte('nom').toLowerCase())));

  /// Cours mis en favori, dans l'espace privé du membre.
  DocumentReference<Map<String, dynamic>> _favoris(String uid) =>
      _col('members').doc(uid).collection('prive').doc('favoris');

  Stream<Set<String>> favoris(String uid) =>
      _favoris(uid).snapshots().map((d) => {...lireTextes(d.data()?['cours'])});

  Future<void> definirFavori(String uid, String coursId, bool favori) =>
      _favoris(uid).set({
        'cours': favori
            ? FieldValue.arrayUnion([coursId])
            : FieldValue.arrayRemove([coursId]),
      }, SetOptions(merge: true));

  // ── Fichiers ───────────────────────────────────────────────────────────────

  /// Envoie un fichier dans l'espace de [uid] et renvoie son chemin. Il n'a pas
  /// d'adresse publique : le serveur remet un lien court à qui y a droit.
  Future<String> envoyerFichier({
    required String dossier,
    required String uid,
    required Uint8List octets,
    required String nom,
    String salleId = '',
  }) async {
    if (institutionId.isEmpty) throw StateError('Aucun établissement ouvert');
    final nomSur = nom.replaceAll(RegExp(r'[^\w.\-À-ÿ ]'), '_');
    final chemin = 'institutions/$institutionId/$dossier/$uid/'
        '${salleId.isEmpty ? '' : '$salleId~'}'
        '${DateTime.now().millisecondsSinceEpoch}_$nomSur';
    await _storage()
        .ref(chemin)
        .putData(octets, SettableMetadata(contentType: typeMime(nom)))
        .timeout(const Duration(minutes: 2));
    return chemin;
  }

  /// Type du fichier d'après son extension : le navigateur l'utilise pour
  /// afficher un PDF ou une image au lieu de les télécharger.
  static String? typeMime(String nom) =>
      switch (nom.split('.').last.toLowerCase()) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'gif' => 'image/gif',
        'webp' => 'image/webp',
        'txt' => 'text/plain',
        'zip' => 'application/zip',
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        _ => null,
      };

  /// Nom d'origine, d'après le chemin renvoyé par [envoyerFichier] ou une
  /// ancienne adresse.
  static String nomFichier(String url) {
    final segments = Uri.tryParse(url)?.pathSegments ?? const [];
    if (segments.isEmpty) return 'Fichier';
    final nom = segments.last.split('/').last;
    return nom.replaceFirst(RegExp(r'^(?:[^~]*~)?\d{10,}_'), '');
  }
}
