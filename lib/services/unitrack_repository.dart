import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:firebase_storage/firebase_storage.dart';

import '../models/absence_model.dart';
import '../models/config_calcul_model.dart';
import '../models/cours_model.dart';
import '../models/devoir_model.dart';
import '../models/edt_model.dart';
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

  UniTrackRepository(this._db, this._storage);

  static const tailleMaxFichier = 20 * 1024 * 1024;

  CollectionReference<Map<String, dynamic>> _col(String nom) =>
      _db.collection(nom);

  static Stream<List<T>> _liste<T>(
    Query<Map<String, dynamic>> requete,
    T Function(Map<String, dynamic>, String) lire,
  ) =>
      requete.snapshots().map(
            (s) => [for (final d in s.docs) lire(d.data(), d.id)],
          );

  // ── Utilisateurs ───────────────────────────────────────────────────────────

  Stream<List<UserModel>> etudiants() => _liste(
        _col('utilisateurs').where('role', isEqualTo: UserRole.etudiant.name),
        (m, id) => UserModel.fromMap({...m, 'uid': id}),
      ).map(_parNom);

  Stream<List<UserModel>> etudiantsDe(Promo promo) => _liste(
        _col('utilisateurs')
            .where('role', isEqualTo: UserRole.etudiant.name)
            .where('niveau', isEqualTo: promo.niveau),
        (m, id) => UserModel.fromMap({...m, 'uid': id}),
      ).map((l) => _parNom(l.where((u) => Promo.de(u) == promo).toList()));

  Stream<List<UserModel>> personnel() => _liste(
        _col('utilisateurs').where('role',
            whereIn: [UserRole.enseignant.name, UserRole.scolarite.name]),
        (m, id) => UserModel.fromMap({...m, 'uid': id}),
      ).map(_parNom);

  static List<UserModel> _parNom(List<UserModel> l) => l
    ..sort((a, b) => '${a.nom} ${a.prenom}'
        .toLowerCase()
        .compareTo('${b.nom} ${b.prenom}'.toLowerCase()));

  Future<void> validerCompte(String uid) =>
      _col('utilisateurs').doc(uid).update({'compteValide': true});

  Future<void> completerPromo(String uid, String filiere, String niveau) =>
      _col('utilisateurs')
          .doc(uid)
          .update({'filiere': filiere, 'niveau': niveau});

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

  Stream<List<CoursModel>> coursPublies(String matiereId) => _liste(
        _col('cours')
            .where('matiereId', isEqualTo: matiereId)
            .where('statut', isEqualTo: StatutCours.publie.name),
        CoursModel.fromMap,
      ).map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Stream<List<CoursModel>> coursEnseignant(String uid) => _liste(
          _col('cours').where('enseignantId', isEqualTo: uid),
          CoursModel.fromMap)
      .map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Future<void> creerCours(CoursModel cours) => _col('cours').add(cours.toMap());

  Future<void> publierCours(String id) =>
      _col('cours').doc(id).update({'statut': StatutCours.publie.name});

  // ── Devoirs et rendus ──────────────────────────────────────────────────────

  Stream<List<DevoirModel>> devoirsDe(Promo promo) => _liste(
          _col('devoirs').where('promoId', isEqualTo: promo.id),
          DevoirModel.fromMap)
      .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline)));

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
  Future<void> soumettreRendu(RenduModel rendu) =>
      _col('rendus').doc(idRendu(rendu.devoirId, rendu.etudiantId)).set({
        ...rendu.toMap(),
        'rendusAt': FieldValue.serverTimestamp(),
        'horodatage': 'serveur',
      });

  Future<void> corrigerRendu(String id, double note, String feedback) =>
      _col('rendus').doc(id).update({
        'note': note,
        'feedback': feedback,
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
      _col('utilisateurs').doc(uid).collection('prive').doc(doc);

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

  // ── Fichiers ───────────────────────────────────────────────────────────────

  /// Envoie un fichier dans l'espace de [uid] et renvoie son adresse.
  Future<String> envoyerFichier({
    required String dossier,
    required String uid,
    required Uint8List octets,
    required String nom,
  }) async {
    final nomSur = nom.replaceAll(RegExp(r'[^\w.\-À-ÿ ]'), '_');
    final ref = _storage()
        .ref('$dossier/$uid/${DateTime.now().millisecondsSinceEpoch}_$nomSur');
    await ref
        .putData(octets, SettableMetadata(contentType: typeMime(nom)))
        .timeout(const Duration(minutes: 2));
    return ref.getDownloadURL();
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

  /// Nom d'origine à partir de l'adresse renvoyée par [envoyerFichier].
  static String nomFichier(String url) {
    final segments = Uri.tryParse(url)?.pathSegments ?? const [];
    if (segments.isEmpty) return 'Fichier';
    final nom = segments.last.split('/').last;
    return nom.replaceFirst(RegExp(r'^\d{10,}_'), '');
  }
}
