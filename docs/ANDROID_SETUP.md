# Configurer Android

Gradle 9.5.0 · AGP 9.3.1 · Kotlin 2.4.20 · identifiant `com.example.uni_track`.

```bash
flutter build apk --debug
```

L'APK est créé dans `build/app/outputs/flutter-apk/app-debug.apk`.

## Signer une version Release

Sans configuration, la version Release est signée avec la clé de debug : utilisable pour un essai, pas pour le Play Store.

1. Créer une clé, hors du dépôt :
   ```bash
   keytool -genkey -v -keystore ~/unitrack.jks -keyalg RSA -keysize 2048 -validity 10000 -alias unitrack
   ```
2. Créer `android/key.properties` (ignoré par Git) :
   ```properties
   storeFile=/chemin/vers/unitrack.jks
   storePassword=VOTRE_MOT_DE_PASSE
   keyAlias=unitrack
   keyPassword=VOTRE_MOT_DE_PASSE
   ```
3. Compiler :
   ```bash
   flutter build appbundle --release
   ```

## Avant le Play Store

Google refuse les identifiants `com.example.*`. Il faudra en choisir un définitif, l'enregistrer dans Firebase, puis remplacer
`applicationId` et `google-services.json`. Il est conservé ici car la configuration Firebase actuelle en dépend.

## Dépannage

- **Émulateur sans réseau** : vérifier le mode avion. L'émulateur Android joint le Mac par l'adresse `10.0.2.2`.
- **Rappels d'échéance** : programmés à quelques minutes près, sans demander l'autorisation d'alarme exacte.
- **`android.newDsl` et `android.builtInKotlin`** sont désactivés car certains plugins n'ont pas encore migré.
