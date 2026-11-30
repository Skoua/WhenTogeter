# WhenTogether

**Meeting planner & world clock** — app iOS native (SwiftUI, iOS 18+, iPhone d'abord).
On fait glisser une frise pour trouver un créneau qui convient à tout le monde, dans tous les
fuseaux horaires. Successeur moderne de World Time Buddy : aucune pub, aucun pistage, aucun
serveur, aucun compte.

> État : `TimeCore` compile et ses **62 tests passent** (Swift 6.0.3, Linux). L'app et le widget
> ont été écrits pour le SDK iOS 18 / Swift 6 mais **n'ont pas encore été compilés dans Xcode**
> (environnement de développement sans macOS) : prévoir une première passe de build dans Xcode.

---

## Sommaire

1. [Fonctionnalités v1](#fonctionnalités-v1)
2. [Architecture](#architecture)
3. [Démarrage rapide](#démarrage-rapide)
4. [Configuration : signature, App Group, CloudKit, liens universels](#configuration)
5. [StoreKit : produits Pro](#storekit--produits-pro)
6. [Tests](#tests)
7. [Localisation](#localisation)
8. [Données de villes (GeoNames)](#données-de-villes-geonames)
9. [Choix techniques](#choix-techniques)
10. [Hors périmètre / suite](#hors-périmètre--suite)

---

## Fonctionnalités v1

| | Gratuit | Pro |
|---|:-:|:-:|
| Lieux (recherche, libellé perso, réordonner, supprimer) | jusqu'à 4 | illimités |
| Frise multi-jours, pas de 15 min, bouton « Maintenant », jour/nuit, décalages, « Demain/Hier » | ✓ | ✓ |
| Heures de travail par lieu + bande de chevauchement | ✓ | ✓ |
| Copier les heures (« 15:00 Paris / 09:00 New York / 18:30 Mumbai ») | ✓ | ✓ |
| Petit widget + widgets écran verrouillé (StandBy compris) | ✓ | ✓ |
| « Proposer un créneau » (3 meilleurs horaires) + événement Calendrier (EventKit) | | ✓ |
| Liens de partage (universal link + `whentogether://`) | | ✓ (l'ouverture d'un lien reste gratuite) |
| Widgets moyen/grand interactifs (−1 h / +1 h) | | ✓ |
| Groupes | | v2 |

Réglages : format 12/24 h (ou système), thème clair/sombre/auto, heures de travail par défaut
(avec « Appliquer à tous les lieux »), Pro / Restaurer les achats, mentions GeoNames.

## Architecture

```
WhenTogether.xcodeproj         Projet Xcode 16 (dossiers synchronisés, objectVersion 77)
├─ Packages/TimeCore/          Swift package — logique pure Foundation, testée, sans UI
│  ├─ Sources/TimeCore/
│  │  ├─ ZoneMath.swift        Heures locales, jours, décalages, durée du jour (23/24/25 h)
│  │  ├─ TimelineLayout.swift  Cellules horaires d'une ligne (suit les heures locales, DST compris)
│  │  ├─ TimeSnapping.swift    Pas de 15 min, conversion glissement → pas
│  │  ├─ WorkingHours.swift    Plages horaires (y compris de nuit) + jours ouvrés
│  │  ├─ Place.swift           Lieu (valeur), statut travail/éveillé/nuit, phases jour/nuit
│  │  ├─ Overlap.swift         Chevauchement des heures de travail
│  │  ├─ SlotSuggester.swift   « Proposer un créneau » (score, séparation, confort)
│  │  ├─ ClockFormatting.swift 12/24 h, texte copié
│  │  ├─ ShareLink.swift       Encodage/décodage des liens de partage
│  │  ├─ City.swift            Catalogue de villes + recherche (accents, noms FR, pays)
│  │  ├─ GeoNamesImporter.swift Parseur du dump cities15000.txt
│  │  ├─ WidgetSupport.swift   Snapshot pour les widgets, décalage ±h, planning des entrées
│  │  └─ FeatureGate.swift     Règles Gratuit / Pro
│  └─ Tests/TimeCoreTests/     Swift Testing (62 tests)
├─ Shared/                     Compilé dans l'app ET le widget : App Group, couleurs, formats
├─ WhenTogether/               Cible app (SwiftUI)
│  ├─ App/                     @main, RootView (thème, deep links, synchro widgets), AppModel
│  ├─ Model/                   PlaceRecord (SwiftData + CloudKit), Persistence, PlaceActions
│  ├─ Timeline/                PlannerScreen, TimelineBoard (frise), PlaceHeader, StripCache
│  ├─ Places/                  Recherche de ville, gestion/édition des lieux
│  ├─ Suggest/                 Proposer un créneau, éditeur d'événement EventKitUI
│  ├─ Store/                   ProStore (StoreKit 2), PaywallView
│  ├─ Settings/                Réglages
│  ├─ Resources/cities.json    500 villes (GeoNames, CC BY 4.0)
│  └─ Localizable.xcstrings, InfoPlist.xcstrings, Assets.xcassets
├─ WhenTogetherWidget/         Extension WidgetKit : Horloges (petit + écran verrouillé),
│                              Planificateur (moyen/grand, Pro, boutons App Intents)
├─ Config/                     Info.plist partiels, entitlements, Products.storekit, AASA
└─ Scripts/                    Génération du catalogue de villes et des String Catalogs
```

### Flux de données

```
           SwiftData (PlaceRecord) ⇄ CloudKit (base privée de l'utilisateur)
                        │ @Query
                        ▼
  App ── [Place] (TimeCore, valeurs) ──► frise, chevauchement, suggestions, liens
                        │ à chaque changement (lieux, réglages, Pro)
                        ▼
     App Group : widget-snapshot.json  ──►  Widgets (lecture seule)
     App Group : UserDefaults (décalage ±h) ◄── App Intent du widget
```

* **Toute conversion horaire passe par `TimeZone`/`Calendar` de Foundation** avec des identifiants
  IANA. Aucun décalage UTC n'est codé en dur : les changements de règles arrivent avec iOS.
* Les widgets n'ouvrent jamais le store SwiftData/CloudKit : l'app leur écrit un petit
  instantané JSON versionné dans le conteneur App Group, puis appelle `reloadAllTimelines()`.
* `TimeCore` ne dépend d'aucun framework Apple d'UI : il se compile et se teste aussi sous Linux.

## Démarrage rapide

Prérequis : **Xcode 16 ou plus récent** (SDK iOS 18, Swift 6).

1. Ouvrir `WhenTogether.xcodeproj`. Xcode résout le package local `Packages/TimeCore`.
2. Cibles **WhenTogether** et **WhenTogetherWidgetExtension** → *Signing & Capabilities* :
   choisir votre **Team** (les capacités iCloud/App Group exigent une équipe, même pour le
   simulateur).
3. Les identifiants (`com.skoua.whentogether`…) sont listés dans [Configuration](#configuration) ; les capacités App Group et iCloud se créent depuis *Signing & Capabilities*.
4. Lancer le schéma **WhenTogether** sur un simulateur iOS 18. `⌘U` lance les tests de TimeCore.

Liens de test (simulateur) :

```sh
xcrun simctl openurl booted "whentogether://s?v=1&t=1768312800&p=Europe/Paris~Paris&p=America/New_York~New%20York&p=Asia/Kolkata~Mumbai"
xcrun simctl openurl booted "whentogether://pro"
```

## Configuration

Identifiants du projet (à changer partout à la fois si besoin) :

| Élément | Valeur | Où |
|---|---|---|
| Bundle id app | `com.skoua.whentogether` | réglages de build de la cible app |
| Bundle id widget | `com.skoua.whentogether.widgets` | cible widget (doit commencer par celui de l'app) |
| App Group | `group.com.skoua.whentogether` | `Config/*.entitlements` + `Shared/AppGroup.swift` |
| Conteneur iCloud | `iCloud.com.skoua.whentogether` | `Config/WhenTogether.entitlements` |
| Domaine des liens | `whentogether.app` | entitlements (associated domains) + `ShareLinkCodec.universalHost` |

### App Groups

1. developer.apple.com → *Identifiers* → *App Groups* → créer `group.<votre.id>` (ou laisser Xcode
   le faire depuis *Signing & Capabilities* → **App Groups**).
2. Cocher ce groupe sur **les deux cibles** (app et widget).
3. Reporter la valeur dans `Shared/AppGroup.swift` (`AppGroup.identifier`).

Sans App Group provisionné, l'app retombe sur *Application Support* : elle fonctionne mais les
widgets restent vides.

### CloudKit (synchro iCloud privée, sans compte)

1. Cible app → *Signing & Capabilities* → **iCloud** → cocher **CloudKit** → créer/sélectionner
   le conteneur `iCloud.<votre.id>` (à reporter dans `Config/WhenTogether.entitlements`).
2. Ajouter **Push Notifications** (déjà présent : `aps-environment`) et **Background Modes →
   Remote notifications** (déjà dans `Config/WhenTogether-Info.plist`) : CloudKit s'en sert
   pour signaler les changements des autres appareils.
3. Lancer l'app une fois en Debug sur un appareil/simulateur connecté à iCloud : SwiftData crée
   le schéma de développement (`CD_PlaceRecord`).
4. **Avant la mise en production** : CloudKit Console → *Schema* → **Deploy Schema Changes…**
   vers *Production*. Sans cette étape, la synchro ne fonctionne pas pour les builds TestFlight/App Store.

Le modèle respecte les règles CloudKit : tous les attributs ont une valeur par défaut, aucune
contrainte d'unicité, aucune relation obligatoire. `ModelConfiguration(cloudKitDatabase: .automatic)`
reste local si iCloud n'est pas disponible (simulateur déconnecté, entitlements absents).

### Liens universels

1. Remplacer `whentogether.app` par votre domaine dans `Config/WhenTogether.entitlements`
   (`applinks:…`) et `Packages/TimeCore/Sources/TimeCore/ShareLink.swift` (`universalHost`).
2. Publier `Config/apple-app-site-association` (en remplaçant `TEAMID`) à
   `https://<domaine>/.well-known/apple-app-site-association`, en `application/json`, sans redirection.
3. Prévoir une page web `/s` de repli (pour ceux qui n'ont pas l'app) — hors périmètre de ce dépôt.

Le schéma `whentogether://` fonctionne sans configuration (`CFBundleURLTypes`).

Format d'un lien : `https://whentogether.app/s?v=1&t=<unix>&p=<IANA>~<nom>[~<geonameid>]&p=…`.
Seul le **nom de ville** est partagé, jamais le libellé personnel (« Maman à Sydney »).

## StoreKit : produits Pro

| Produit | Type | Product ID | Prix indicatif |
|---|---|---|---|
| Pro à vie | Non consommable | `whentogether.pro.lifetime` | 8,99 € |
| Pro annuel | Abonnement auto-renouvelable (groupe « WhenTogether Pro ») | `whentogether.pro.yearly` | 7,99 €/an |

**Tests locaux** : `Config/Products.storekit` est référencé par le schéma (*Edit Scheme → Run →
Options → StoreKit Configuration*). Si Xcode ne le sélectionne pas automatiquement, le choisir à
la main. *Debug → StoreKit → Manage Transactions* permet de rembourser/expirer pour tester la
perte du statut Pro et « Restaurer les achats ».

**App Store Connect** :
1. Créer l'app avec le même bundle id, signer l'accord *Paid Apps*.
2. *Monetization → In-App Purchases* : créer `whentogether.pro.lifetime` (Non-Consumable).
3. *Subscriptions* : créer le groupe « WhenTogether Pro » puis `whentogether.pro.yearly` (1 an).
4. Renseigner noms/descriptions FR + EN, prix, capture d'écran de revue, puis soumettre les
   achats avec la première version de l'app.
5. Remplacer l'URL de confidentialité `https://whentogether.app/privacy` (`PaywallView`) par la vôtre.

Côté code (`Store/ProStore.swift`) : `Transaction.currentEntitlements` (vérifiées, non révoquées,
non expirées) détermine le statut ; `Transaction.updates` est écouté dès le lancement ;
« Restaurer les achats » appelle `AppStore.sync()`. Le statut est mis en cache dans l'App Group
(pas de clignotement « Gratuit » au lancement, lecture par les widgets).

## Tests

Les tests vivent dans le package `TimeCore` (Swift Testing) :

```sh
cd Packages/TimeCore && swift test            # macOS
# Linux / CI sans Mac :
docker run --rm -v "$PWD":/repo -w /repo/Packages/TimeCore swift:6.0-noble swift test
```

Dans Xcode : `⌘U` sur le schéma WhenTogether (la cible `TimeCoreTests` y est rattachée).

| Suite | Contenu |
|---|---|
| Daylight saving transitions | US (8 mars / 1er nov. 2026), UE (29 mars / 25 oct.), Australie (5 avril / 4 oct.), jours de 23 h et 25 h, cellules sautées/répétées, Adélaïde, Lord Howe (décalage de 30 min), heures de travail à travers le changement, écart Paris–New York qui passe à 5 h |
| Non-integer offsets… | Kolkata +5:30, Kathmandu +5:45, Yangon +6:30, Adélaïde, St. John's ; Phoenix et Honolulu sans heure d'été ; arrondi au quart d'heure dans toutes les zones |
| Date changes in the timeline | Marqueurs demain/hier, écart de 2 jours (Kiritimati/Pago Pago), passage d'année, minuit sauté (Santiago), texte copié avec (+1)/(−1) |
| Proposer un créneau / Overlap | Paris + New York + Mumbai (16:00, 15:00, 17:00), non-chevauchement, week-end, semaine dimanche–jeudi, durée, jour de 23 h, horaires de nuit, chevauchement Kathmandu au quart d'heure |
| Share links | Aller-retour universel et `whentogether://`, format exact, caractères spéciaux, liens invalides, plafond de villes |
| City catalog / GeoNames | Recherche sans accents, noms français, classement, pays localisés, import TSV, validation du `cities.json` embarqué |
| Widget support | Entrées à la minute, couverture d'une transition DST, expiration du décalage ±h, snapshot, règles Pro, formats 12/24 h |

## Localisation

* String Catalogs : `WhenTogether/Localizable.xcstrings`, `WhenTogether/InfoPlist.xcstrings`,
  `WhenTogetherWidget/Localizable.xcstrings`. Langue source : anglais ; traduction française complète
  (pluriels gérés pour « Lien partagé · N lieux »).
* Après ajout de textes : `python3 Scripts/build_string_catalogs.py` (échoue s'il manque une
  traduction FR). Xcode synchronise aussi les catalogues à la compilation.
* Les dates sont formatées par `Date.FormatStyle` dans le fuseau de chaque lieu ; les heures via
  `ClockFormatting` pour respecter le réglage 12/24 h partout (y compris dans les widgets).

## Données de villes (GeoNames)

`WhenTogether/Resources/cities.json` contient **500 villes** (333 fuseaux IANA) : toutes les
capitales, la plus grande ville de chaque fuseau (≥ 50 000 hab.), une liste de pôles d'affaires,
puis les plus peuplées (max. 12 par pays). Chaque entrée : id GeoNames, nom, pays, fuseau IANA,
coordonnées, population, région (US/CA/AU) et nom français si différent (« Londres », « Pékin »…).

* Source : [GeoNames](https://www.geonames.org) `cities15000`, licence **CC BY 4.0** — crédit
  « Données de lieux © GeoNames » affiché dans la recherche et les Réglages.
* Régénérer : `python3 Scripts/generate_cities.py --geonames-txt cities15000.txt --country-info countryInfo.txt --out WhenTogether/Resources/cities.json`
  (accepte aussi le miroir JSON du paquet PyPI `geonamescache`).
* Import complet futur (~33 000 villes) : `GeoNamesImporter.parse(_:)` lit directement
  `cities15000.txt` et `CityCatalog.merging(_:)` fusionne sans doublon.

## Choix techniques

**Frise.** Un `ScrollView` horizontal transparent fournit le défilement natif (inertie, accessibilité)
et un `ScrollTargetBehavior` aligne le centre de l'écran sur un quart d'heure. Les lignes sont
dessinées dans un `Canvas` pour la seule fenêtre visible : toutes les lignes sont exactement
alignées sur le même instant, quel que soit le fuseau (+5:45 compris), sur ±4 mois
(re-centrage automatique au-delà). Les cellules suivent les heures **locales** de chaque ligne
(23 cellules un jour de 23 h). `StripCache` mémorise le calcul par tranches de 6 h. Toucher la
frise y saute ; « Aller à une date » et les flèches changent de jour ; un retour haptique marque
chaque quart d'heure.

**Ton visuel.** Ludique mais sobre : typo arrondie, drapeau du pays dans une bulle teintée selon
la disponibilité (badge travail/éveillé/nuit qui rebondit quand il change), aube pêche et
crépuscule lavande dans la frise, petit soleil à midi et lune à minuit, chiffres qui défilent,
et une pastille « Tout le monde est dispo ! » (avec retour haptique) quand le curseur entre dans
le chevauchement.

**Pas de 15 min.** Tous les décalages UTC en usage sont des multiples de 15 min : arrondir
l'instant absolu au quart d'heure tombe sur un quart d'heure dans toutes les zones (testé).

**Référence.** Le premier lieu est la référence : décalages (« +4:30 h »), marqueurs « Demain/Hier »
et jour affiché sont relatifs à lui. Menu « … » d'une ligne → *Utiliser comme référence*.

**Proposer un créneau.** Chaque quart d'heure du jour (dans le fuseau de référence, jours de 23/25 h
compris) est évalué sur toute la durée : nombre de lieux en heures de travail (jours ouvrés
compris), puis éveillés (7:00–23:00), puis « confort » (distance au bord des plages), puis le plus
tôt. Les 3 suggestions sont espacées d'au moins max(durée, 1 h).

**EventKit.** `EKEventEditViewController` (EventKitUI) s'exécute hors processus depuis iOS 17 :
aucune autorisation calendrier n'est demandée, l'utilisateur relit et choisit le calendrier.

**Widgets.** Une entrée par minute sur l'heure suivante (+ chaque transition DST et l'expiration du
décalage ±h), politique `.atEnd`. Les heures locales sont recalculées à l'affichage depuis l'instant
absolu, donc un changement d'heure ou minuit au milieu de la timeline s'affiche correctement.
L'app recharge les timelines quand les lieux/réglages/Pro changent et sur
`significantTimeChangeNotification` / `NSSystemTimeZoneDidChange`. Rendu adapté aux modes
`vibrant`/`accented` (écran verrouillé, StandBy de nuit) via `widgetAccentable()`. Le décalage
±h des boutons expire après 15 min d'inactivité.

**Confidentialité.** Aucun SDK tiers, aucune requête réseau hormis CloudKit (iCloud de
l'utilisateur) et l'App Store.

## Hors périmètre / suite

Hors v1 : Mac, Apple Watch, Live Activities, jours fériés, Google Calendar, visionOS, Siri (v2).

Pistes v2 : groupes de lieux (Pro), raccourcis Siri/App Intents, import GeoNames complet,
widget configurable (choix des lieux via `AppIntentConfiguration`), page web de repli pour les liens.
