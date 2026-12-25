"""Regenere firestore.indexes.json depuis formesListes. A lancer a la racine."""
import json,re
src=open('lib/core/listes/requete_liste.dart').read()
bloc=src[src.index('formesListes ='):src.index('};',src.index('formesListes ='))]
ix=[{"collectionGroup":"tickets","queryScope":"COLLECTION_GROUP","fields":[{"fieldPath":"statut","order":"ASCENDING"},{"fieldPath":"majLe","order":"DESCENDING"}]},
{"collectionGroup":"cours","queryScope":"COLLECTION","fields":[{"fieldPath":"matiereId","order":"ASCENDING"},{"fieldPath":"statut","order":"ASCENDING"},{"fieldPath":"cible","order":"ASCENDING"}]}]
def add(c,*f): ix.append({"collectionGroup":c,"queryScope":"COLLECTION","fields":[({"fieldPath":n,"arrayConfig":"CONTAINS"} if o=='C' else {"fieldPath":n,"order":"ASCENDING" if o=='A' else "DESCENDING"}) for n,o in f]})
add('commentaires',('masque','A'),('le','D'))
add('examens',('visible','A'),('promoId','A'),('debut','A'))
add('frais',('campusId','A'),('solde','A'))
add('heures',('uid','A'),('date','A'))
add('examens',('surveillantId','A'),('debut','A'))
# UniTrack Connect
add('profils',('alertes','A'),('cles','C'))
add('profils',('mode','A'),('alertes','A'))
add('disponibilites',('statut','A'),('expireLe','A'))
add('disponibilites',('uid','A'),('majLe','D'))
add('disponibilites',('disciplines','C'),('publieeLe','D'))
add('offres',('statut','A'),('limite','A'))
add('offres',('statut','A'),('publieeLe','D'))
add('offres',('statut','A'),('disciplines','C'),('publieeLe','D'))
add('offres',('institutionId','A'),('majLe','D'))
add('offres',('institutionId','A'),('campusId','A'),('majLe','D'))
add('fils',('enseignantId','A'),('dernierLe','D'))
add('fils',('institutionId','A'),('recruteurs','C'),('dernierLe','D'))
add('fils',('institutionId','A'),('creeLe','D'))
add('candidatures',('uid','A'),('majLe','D'))
add('candidatures',('institutionId','A'),('recruteurs','C'),('majLe','D'))
add('engagements',('uid','A'),('debut','D'))
add('engagements',('institutionId','A'),('debut','D'))
add('engagements',('institutionId','A'),('campusId','A'),('debut','D'))
add('partages',('statut','A'),('expireLe','A'))
add('partages',('uid','A'),('partageLe','D'))
add('notifications',('type','A'),('lu','A'),('creeLe','D'))
def groupe(c,*f): add(c,*f); ix[-1]['queryScope']='COLLECTION_GROUP'
groupe('notifications',('lien.id','A'),('type','A'),('caduque','A'))
groupe('heures_vacation',('uid','A'),('mois','A'))
groupe('heures_vacation',('institutionId','A'),('mois','A'))
for m in re.finditer(r"'(\w+)':\s*_forme\((.*?)\),\n",bloc,re.S):
    c,a=m[1],m[2]; tri=re.match(r"\s*'(\w+)'",a)[1]; sens='A' if 'recent: false' in a else 'D'
    fs=re.search(r"filtres: \{(.*?)\}",a,re.S); fs=re.findall(r"'(\w+)'",fs[1]) if fs else []
    if 'parCampus: true' in a: fs.append('campusId')
    for f in fs: add(c,(f,'A'),(tri,sens))
    if 'cherchable: false' not in a: add(c,('recherche','C'),(tri,sens))
    if c=='members': add(c,('roles','C'),(tri,sens))
j=json.load(open('firestore.indexes.json'))
for c,f in (('members','accesAu'),('notifications','expireLe')):
    if not any(o['collectionGroup']==c and o['fieldPath']==f for o in j['fieldOverrides']):
        j['fieldOverrides'].append({"collectionGroup":c,"fieldPath":f,"indexes":[{"order":"ASCENDING","queryScope":"COLLECTION"},{"order":"ASCENDING","queryScope":"COLLECTION_GROUP"}]})

out='{\n  "indexes": [\n'+',\n'.join('    '+json.dumps(i) for i in ix)+'\n  ],\n  "fieldOverrides": [\n'+',\n'.join('    '+json.dumps(i) for i in j['fieldOverrides'])+'\n  ]\n}\n'
open('firestore.indexes.json','w').write(out); print(len(ix))
