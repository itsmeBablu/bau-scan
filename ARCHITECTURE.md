# Architecture — dWalkScan (miroir français)

## Continuation locale de l'assemblage — 9 décembre 2026

La présentation ARView utilise la session AR du coordinateur avec
RoomCaptureSession/RoomBuilder, une seule action Terminer et StructureBuilder.
Validation appareil en attente. Propositions de capture, placement conjoint et
corrections restent séparés des formats natifs inchangés. Les exports de projet
utilisent une hiérarchie USD directe, les vides d'escalier confirmés et des
sources optionnelles. Voir `docs/assembly/IMPLEMENTATION_STATUS_2026-12-09.md` ;
compilation Apple et lecteurs indépendants non exécutés, objectif non terminé.

## Ajustements locaux — 2 décembre 2026

PlanWindowSymbol et les solides `planCut` séparent les fenêtres 2D des hachures ;
les allèges et linteaux 3D restent inchangés. Les indicateurs de couverture et de
cohérence de profondeur Technik sont temporaires et Foundation-only. Les deltas
d'ancrages, sauvegardes d'annotations regroupées et archives de carte hors UI
visent la fluidité sans modifier la capture House ni les formats natifs. Voir
`docs/CAPTURE_REFINEMENTS_2026-12-02.md`. Builds Apple et validation appareil en attente.

## Transfert de projet et corbeille — 1 décembre 2026

Transfert AirDrop approuvé via un paquet indépendant `.dwalkproject` : paquets
natifs d'origine, sources Studio, notes et exports. ProjectTransferPackage et
ProjectPayload valident la copie ; ProjectReceiptStore conserve un reçu séparé
pour le badge « Empfangen ». ProjectBinStore journalise le retrait réversible
pendant cinq jours et le nettoyage au retour au premier plan. Les formats natifs
et les cycles de capture restent inchangés. Voir `docs/PROJECT_TRANSFER_AND_BIN.md`
pour le format, les limites de récupération et les contrôles Apple non vérifiés.

## Audit du système de design — S0, 2026-11-26

S1 : AppTheme.swift est déplacé dans DesignSystem/, avec DS.swift, ExportPalette
fixe et Colors.xcassets. Les 20 couleurs ont quatre variantes ; l'accent est ambre
sur fond clair et jaune sur fond sombre. Huit teintes bleues forcées sont retirées.
Les styles système natifs et les couleurs d'export sont conservés. Aucun cycle AR
ni format de stockage n'est modifié. Tests Apple et jugement visuel non vérifiés.
Les composants S2 et la migration des vues S3 restent à réaliser.

L'inventaire détaillé et les fichiers concernés figurent dans la section « Design
system — S0 audit » d'ARCHITECTURE_EN.md. S0 ne modifie aucun code de production.
Réutiliser AppTheme.swift et les modificateurs liquidGlass, puis les faire évoluer
dans DesignSystem/ ; ne pas créer un second thème. Conflit confirmé : AccentColor
jaune sans variantes et huit surcharges de teinte bleue, dont une à la racine.
Inventaire lexical : 6 couleurs RGB, 86 candidats de couleurs nommées, 9 tailles
de police fixes, 31 rayons, 82 espacements, 41 matériaux, 59 styles de boutons,
11 teintes, 3 ombres et 2 animations. Les couleurs de rendu/export restent séparées.
Compilation Apple, contraste et vérification visuelle non effectués pour S0.

**Plateformes :** iPhone (iOS 18+, LiDAR) scanne, visualise, exporte · Mac (macOS 15+) visualise, mesure, exporte, imprime, se met à jour via Sparkle · iCloud Drive synchronise les deux et expose les fichiers aux apps tierces. Une seule base de code, deux cibles XcodeGen (`RoomScanner`, `RoomScannerMac`), une dépendance SPM (Sparkle, Mac seulement). Dépôt public `BabuReddy/dWalkScan`, landing page GitHub Pages (`/docs`).

_Source de vérité : `ARCHITECTURE_EN.md`. Éditer les deux dans le même tour._

Correction de l’audit de compilation (phase 0) : `project.yml` définit actuellement
GoogleSignIn pour les deux cibles et Sparkle pour macOS, contrairement à l’ancien
résumé ci-dessus. Le mode du langage Swift est 5.9. La CI de référence utilise
la chaîne par défaut de macos-26 ; les versions minimales restent iOS 18 et macOS
15. Les nouvelles API sont protégées par des conditions de compilation et de
plateforme ; les anciennes chaînes restent non vérifiées. Les compilations Apple
sont NON VÉRIFIÉES sur cet hôte Windows.

## Vue d'ensemble

```
UI SwiftUI ─▶ RoomCaptureView (Apple RoomPlan) ─▶ CapturedRoom
                                                     │
                                          FloorPlanBuilder
                                                     ▼
                        House { Story { [FloorPlan] } }  (pivot, Swift pur ; v1 = 1 pièce)
                                                     │
        ┌──────────────┬──────────────┬──────────────┼──────────────┬──────────────┐
   PlanRenderer     SVGExporter   DXFExporter   USDZExporter   JSONExporter   PlanSceneBuilder
   (PDF / PNG /                                 └▶ ModelIOConverter            └▶ RealityView (SwiftUI)
    texture sol)                                    (OBJ/STL/PLY)                 3D orbite · 2D zénith · AR (iOS)
                                                     │
                                        ExportService ─▶ ShareLink
                                                     │
                RoomStore ─▶ StorageLocation (conteneur iCloud │ repli local)
                  <conteneur>/Documents/Rooms/<uuid>.roomscan  ·  <conteneur>/Documents/Exports/<Pièce>/
                  UbiquityMonitor (NSMetadataQuery, téléchargement, conflits)  ⇄  iPhone ↔ Mac ↔ Fichiers / Finder
```

## Couches

| Couche | Dossier | Responsabilité | Dépend de |
|---|---|---|---|
| App | `RoomScanner/App` | Point d'entrée, état global observable, injection de dépendances | UI, Storage |
| Scan (iOS seulement) | `RoomScanner/Scan` | Enveloppe `RoomCaptureView`, **possède l'`ARSession` injectable** (repère partagé pour le multi-pièces v2), delegate → `CapturedRoom`, traduction des erreurs | RoomPlan, ARKit |
| Domain | `RoomScanner/Domain` | `ScanInput` (instantané neutre), types pivots `FloorPlan` / `House` / `Story`, `FloorPlanBuilder` (ScanInput → projection 2D), `WallGeometry` (boîtes de murs / panneaux partagés par le visualiseur et l'export de maillage), `Measurements`, `RoomNaming` ; v2 : `StructureInput` (scans par pièce en repère monde partagé + surfaces fusionnées), `StoryDetector` (niveaux par hauteur de sol), `HouseBuilder` (StructureInput → `House`) | Foundation, simd uniquement |
| Viewer | `RoomScanner/Viewer` | `PlanSceneBuilder` (House → entités RealityKit), `ViewerView` (`RealityView` SwiftUI, commune iOS/macOS), `ViewerMode` (caméra 3D / 2D zénith), `ARPlacementController` (iOS : `SpatialTrackingSession`, ancres de plan, 1:20 / 1:50 / 1:1), `ViewerControls` | Domain, RealityKit, Export (texture sol via `PlanRenderer`) |
| Export | `RoomScanner/Export` | `ExportFormat` (groupes, `UTType`), `ExportService` (dossier temporaire, noms de fichiers assainis, `availableFormats`), `PlanRenderer` (PDF/PNG/vignette/texture sol), `SVGExporter`, `DXFExporter` ; USDZ copié du paquet ; `PlanMeshBuilder` + `MeshWriters` (OBJ/STL/PLY depuis le plan), `ModelIOConverter` (maillage du scan) | Domain, Core Graphics, Model I/O, RoomPlan (USDZ) |
| Storage | `RoomScanner/Storage` | `RoomStore` (CRUD des paquets `.roomscan` et `.housescan`, activation/bascule iCloud, import, exports vers `Exports/<Pièce>/`), `RoomPackage` (UTType, `NSFileCoordinator`), `StorageLocation` (racine iCloud ou locale), `RoomRecord`, `CloudAvailability` (résolution du conteneur hors main thread, migration `setUbiquitous`), `UbiquityMonitor` (`NSMetadataQuery` → `CloudItemStatus`, téléchargement auto), `ConflictResolver` (`NSFileVersion`, la plus récente gagne, copie « (conflit) » sous nouvel UUID) | Domain, Export (vignette), Foundation |
| Sync | `RoomScanner/Sync` | `UbiquityMonitor` (liste live `NSMetadataQuery`, téléchargement à la demande, état par pièce), `CloudAvailability` (bascule iCloud ↔ local, migration), `ConflictResolver` (`NSFileVersion`) | Storage, Foundation |
| MacUI | `RoomScanner/MacUI` (cible macOS uniquement) | `MacRootView` (`NavigationSplitView`, recherche, menu contextuel, glisser du paquet), `MacAppState` (sélection + actions de menu via `focusedSceneValue`), `MacMenuCommands` (⌘O importer, ⌘E exporter + sous-menu par format, ⌘P imprimer, ⇧⌘R Révéler dans le Finder, ouvrir le dossier), `PrintController` (`NSPrintOperation` sur le PDF vectoriel), `DragExportProvider` (`NSItemProvider.registerFileRepresentation`, généré à la demande), `OpenWithMenu` (`NSWorkspace.urlsForApplications(toOpen:)`), `MacEmptyStateView`, `UpdaterController` (Sparkle `SPUStandardUpdaterController`, démarré seulement si `SUPublicEDKey` est présente) | UI, Export, AppKit, Sparkle |
| UI | `RoomScanner/UI` | Écrans SwiftUI : liste (confirmation de suppression, réglages), détail (Plan 2D / 3D / Mesures), feuille d'export, `CloudStatusBadge`, écrans d'erreur, `SettingsView` (bascule iCloud, dossier, mises à jour sur Mac, à propos) | App, Domain, Export, Storage, QuickLook |

Règles : **Domain, Export, Storage et Sync n'importent jamais SwiftUI, UIKit ni AppKit** ; dans Viewer, `PlanSceneBuilder` est du RealityKit pur (testable), seuls `ViewerView`/`ViewerControls` sont SwiftUI ; Export ne dépend de RoomPlan que dans `USDZExporter` ; `PlanRenderer` est en Core Graphics pur (`CGContext` PDF et bitmap) pour rendre à l'identique sur les deux plateformes ; `Scan/` et `ARPlacementController` sont exclus de la cible macOS (RoomPlan n'existe pas sur macOS, vérifié).
Tout ce qui est sous l'UI est testable sur simulateur à partir de fixtures JSON.

## Types clés

- `CapturedRoom` (Apple, `Codable`) — persisté tel quel dans `room.json` ; source de vérité pour la fusion v2. **Lisible sur iOS seulement** (RoomPlan n'existe pas sur macOS).
- `ScanInput` — instantané neutre d'un scan (`ScanSurface`/`ScanObject` : catégorie, `dimensions`, `transform` simd, confiance, parent, coins). Produit par `CapturedRoomAdapter` (`Scan/`, iOS) ; seule entrée de `FloorPlanBuilder` ; ce que les tests et fixtures utilisent sur les deux plateformes. Persisté en `scan.json`.
- `House` — `stories: [Story]`, `Story` — `index, rooms: [FloorPlan]`. Tous les renderers, le scene builder et les exporteurs prennent une `House` ; en v1 elle contient toujours une pièce (D14).
- `FloorPlan` — `walls: [Wall]`, `openings: [Opening]`, `objects: [PlacedObject]`, `floorPolygon: [Point2D]`, `ceilingHeight: ClosedRange<Double>`, `bounds`, `transform` (placement dans le repère maison, identité en v1). Mètres, `Double`, `Codable`, `Equatable`. Persisté en `plan.json` (avec `schemaVersion`) pour que le Mac le lise sans RoomPlan ; recalculé depuis `room.json` sur iPhone quand le schéma change.
- `RoomMeasurements` — surface (lacet), périmètre, hauteur min/max, listes par élément.
- `HouseMeasurements` — surface de la maison = **union** des pièces de chaque niveau (les niveaux sont additionnés puisqu'ils se superposent en plan), nombre de pièces et de niveaux. Deux pièces mitoyennes se recouvrent légèrement (épaisseur des murs, contours de scan imprécis) : sommer leurs aires double-compte ce recouvrement — mesuré à +2,14 m² sur la première maison réelle (D27). `Polygon2D.unionArea` applique l'inclusion–exclusion et ne découpe jamais que par un triangle, seul cas où Sutherland–Hodgman est valide.
- `RoomNaming` — une pièce est nommée depuis **toutes** les sections RoomPlan de sa capture (« Salle à manger / Cuisine ») : un `CapturedRoom` peut en porter plusieurs. `.unidentified` est écarté dès qu'une autre section existe ; les doublons sont numérotés (« Chambre 2 »).
- **Aucun dédoublonnage au niveau maison (D26)** — sur la première vraie `CapturedStructure`, aucun identifiant de mur n'est partagé entre deux pièces : `StructureBuilder` écarte 7 murs de pièce et en synthétise 3 (52 → 48), et fusionne les 3 sols de pièce en 1. Portes, fenêtres, ouvertures et objets passent inchangés. Le mur mitoyen est donc une reconstruction, pas un doublon repérable — `StructureInput.mergedWalls` / `mergedFloors` portent les surfaces fusionnées d'Apple pour la géométrie de la maison ; les `FloorPlan` par pièce restent la source du par-pièce.
- `ExportFormat` — `pdf, png, svg, dxf, usdzParametric, usdzMesh, obj, stl, ply, json, zip` avec `UTType`, extension, libellé localisé.
- `RoomRecord` — `meta.json` : `id, name, createdAt, label, areaM2, storyIndex, schemaVersion`.
- `RoomPackage` — le paquet `.roomscan` (UTType `io.github.itsmebablu.dwalkscan.room`, conforme à `com.apple.package`) : `room.json`, `room.usdz`, `meta.json`, `thumbnail.png`. Vu comme un seul fichier dans Fichiers/Finder ; double-clic ouvre l'app Mac ; envoyable par AirDrop.
- `StorageLocation` — protocole sur la racine de stockage : conteneur iCloud (`iCloud.io.github.itsmebablu.dwalkscan`) si `ubiquityIdentityToken != nil`, sinon Documents local.

## Conventions de coordonnées

- RoomPlan : Y vers le haut, sol = plan XZ, mètres. `transform` (4×4) + `dimensions` (largeur, hauteur, profondeur).
- Segment de mur : centre `(t.x, t.z)`, direction = colonne 0 du `transform` projetée sur XZ ; extrémités = centre ± dir × largeur/2.
- Plan 2D : `x_plan = x_room`, `y_plan = −z_room` (vue de dessus). Épaisseur graphique des murs : 0,10 m constant (non mesurée par RoomPlan).
- Hauteur d'allège = `(t.y − hauteur/2) − y_sol`.

## Visualiseur RealityKit (D13)

- **`RealityView`** SwiftUI (iOS 18+ / macOS 15+ — la raison des cibles de déploiement), un seul composant partagé par les deux plateformes. `content.camera = .virtual` pour les modes 3D et 2D avec les contrôles intégrés `realityViewCameraControls(.orbit)` / `.pan` + `.dolly` ; `content.camera = .spatialTracking` pour l'AR sur iOS (passthrough caméra, `SpatialTrackingSession`, `AnchorEntity(.plane(.horizontal, …))`).
- Scène **paramétrique**, construite depuis `House` par `PlanSceneBuilder` : une entité racine par maison, une enfant par pièce (positionnée par `FloorPlan.transform`) ; murs = `generateBox` (longueur × hauteur × 0,10 m), murs avec ouvertures découpés en 3 boîtes + panneau (porte : boîte fine brune ; fenêtre : boîte bleue translucide) ; sol = `generatePlane` texturé (`UnlitMaterial`) avec le PNG du plan 2D produit par `PlanRenderer` ; objets = boîtes grises translucides + libellé ; cotes 3D en option.
- Modes : **3D** (`.virtual`, contrôles orbite), **2D** (`.virtual`, `PerspectiveCamera` au zénith, murs aplatis à 0,02 m, pan/dolly seulement), **AR** (iOS seulement — `.spatialTracking`, ancres de plans horizontaux, toucher pour poser à 1:20 / 1:50 / 1:1, glisser / pivoter à deux doigts). Changer de mode ne touche que `content.camera`, la caméra virtuelle et la visibilité des murs ; les entités sont construites une fois.
- QuickLook sur `room.usdz` conservé en bouton secondaire « Aperçu rapide ».

## Spécification des exports (résumé)

| Format | Implémentation | Unités |
|---|---|---|
| PDF | `PlanRenderer.pdfData` — `CGContext` PDF (Core Graphics / Core Text), A4 paysage, échelle standard (1:20/25/50/100), cartouche ; sert aussi à l'impression Mac | pt |
| Texture sol | `PlanRenderer` mode « texture » (sans cartouche), consommé par `PlanSceneBuilder` | px |
| PNG | `PlanRenderer.pngData` — `CGContext` bitmap @3× + `CGImageDestination` | px |
| SVG | `SVGExporter`, écrivain texte, `viewBox` en mm (y inversé), `<g id>` floors/objects/walls/doors/windows/openings/dimensions/text, flèches `marker`, arc de porte `<path>` | mm |
| DXF | `DXFExporter` R12 ASCII : `HEADER` (`$ACADVER` AC1009, `$INSUNITS`=6, `$EXTMIN/MAX`), `TABLES` LTYPE/LAYER (WALLS, DOORS, WINDOWS, OPENINGS, FLOOR, OBJECTS, DIMENSIONS, TEXT)/STYLE, `ENTITIES` (murs et objets en `POLYLINE` fermées, `ARC` de porte, cotes `LINE` + ticks + `TEXT` centré) | m |
| USDZ | `CapturedRoom.export(to:exportOptions:)` au scan : `.parametric` → `room.usdz`, `.mesh` → `room-mesh.usdz` ; les exports les copient (Model I/O ne sait pas écrire d'USDZ, vérifié) | m |
| OBJ/STL/PLY | par défaut : `PlanMeshBuilder` (`TriangleMesh` depuis `House` : boîtes de murs via `WallGeometry`, panneaux portes/fenêtres, dalle polygonale, objets ; groupes walls/doors/windows/floor/objects) + `MeshWriters` (OBJ texte, STL binaire, PLY ASCII) ; option « maillage du scan » : `ModelIOConverter` (`MDLAsset(url: room-mesh.usdz).export(to:)`), hors main thread | m, y haut, z = −y_plan |
| ZIP | `ArchiveExporter` : tous les exports + `README.txt` localisé dans `<Pièce>/`, compressés via `NSFileCoordinator(.forUploading)` (sans dépendance, iOS + macOS) | — |
| JSON | contenu de `plan.json` (`FloorPlan`, `RoomPackage.encoder`) — lisible sur les deux plateformes, contrairement au `room.json` Apple | m |
| ZIP | tout ce qui précède + README.txt | — |

## Organisation du stockage et synchronisation iCloud (D6, D16, D17)

```
<racine>/Documents/                    racine = conteneur iCloud (affiché « iCloud Drive / dWalkScan ») ou repli local
  Rooms/<uuid>.roomscan/               paquet = un seul fichier dans Fichiers / Finder
    room.json       CapturedRoom (source de vérité ; lisible sur iOS seulement)
    scan.json       ScanInput (instantané neutre)
    plan.json       FloorPlan (schemaVersion) — lu par le Mac et les exporteurs
    room.usdz       export paramétrique, écrit à la sauvegarde
    room-mesh.usdz  maillage brut du scan (optionnel, capture iPhone seulement)
    meta.json       RoomRecord
    thumbnail.png   aperçu du plan 600×400
  Exports/<Nom de la pièce>/<Nom>.pdf|dxf|svg|usdz|obj…   « Enregistrer dans iCloud Drive » — lisible par toute app 2D/3D sur les deux appareils
  Houses/<uuid>.housescan/             v2 — un paquet par maison (UTType io.github.itsmebablu.dwalkscan.house)
    meta.json             HouseRecord (nom, nombre de pièces/niveaux, surface)
    house.json            House (niveaux → FloorPlans, repère monde partagé) — recalculé depuis structure.json quand il existe
    structure.json        StructureInput (neutre : ScanInputs par pièce + surfaces fusionnées)
    structure-apple.json  CapturedStructure (lisible sur iOS seulement ; source de vérité)
    rooms/<uuid>.roomscan paquets de pièces imbriqués (non listés comme pièces libres)
    house.usdz            export paramétrique de la structure entière
    thumbnail.png         aperçu du rez-de-chaussée
```
- Racine choisie au lancement par `StorageLocation` ; migration local → iCloud proposée quand iCloud devient disponible.
- Liste live via `NSMetadataQuery` (portée documents ubiquitaires, `*.roomscan`), badge d'état d'après les clés downloading/uploaded ; téléchargement à la demande via `startDownloadingUbiquitousItem`.
- Toute lecture/écriture passe par `NSFileCoordinator` ; un paquet est écrit en une seule opération coordonnée pour arriver complet sur l'autre appareil.
- Conflits (`NSFileVersion`) : la plus récente gagne, l'autre est conservée en `<nom> (conflit).roomscan` — un scan n'est jamais perdu.
- Info.plist des deux cibles : `NSUbiquitousContainers` avec `NSUbiquitousContainerIsDocumentScopePublic = true`, `NSUbiquitousContainerName = "dWalkScan"` ; `UTExportedTypeDeclarations` pour `.roomscan` ; Mac ajoute `CFBundleDocumentTypes`.
- Entitlements : iCloud Documents + conteneur `iCloud.io.github.itsmebablu.dwalkscan` (les deux — créé automatiquement par `xcodebuild -allowProvisioningUpdates`, comme pour TheNews) ; Mac ajoute App Sandbox, fichiers choisis par l'utilisateur r/w, impression, client réseau, exceptions Sparkle `mach-lookup` (`-spks`, `-spki`) ; un `-Release.entitlements` fixe `icloud-container-environment = Production` pour le DMG.
- Les exports temporaires vivent dans `tmp/` et sont regénérés à la demande. iOS garde `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` pour le dossier local de repli.

## Gestion des erreurs

`enum AppError: LocalizedError` — `unsupportedDevice`, `cameraDenied`, `scanFailed(RoomPlan.Error)`,
`exportFailed(format, underlying)`, `storageFailed`, `cloudUnavailable`, `downloadFailed`, `conflictResolved(kept:)`. `room.json` est écrit **avant** toute conversion :
un échec d'export ne perd jamais un scan. Les erreurs RoomPlan sont traduites en messages localisés lisibles.

## Auto-update Mac (D18)

Sparkle 2 (SPM, cible Mac seulement). `SUFeedURL` → `appcast.xml` à la racine du dépôt sur `main` (raw GitHub) ; `SUPublicEDKey` embarquée ; la clé privée EdDSA vit dans le trousseau de connexion (compte `RoomScanner`), générée **une seule fois** et sauvegardée — jamais régénérée. App sandboxée → `SUEnableInstallerLauncherService = YES`. `Scripts/release.sh` (issu de `Templates/Scripts/release-full.sh`) construit, signe (Developer ID, hardened runtime), notarise, agrafe, empaquette le DMG dans `release/`, lance `sign_update` et réécrit `appcast.xml`.

## Livraison (D19)

Dépôt public `BabuReddy/dWalkScan`. Une branche par phase `feat/phase-N-<nom>` → PR → merge sur `main`, enchaînées sans validation intermédiaire ; tags et GitHub Releases toujours confirmés par Vincent. Landing page `docs/index.html` (GitHub Pages depuis `/docs`, trilingue, `assets/base.css` du hub), une ligne dans le hub `BabuReddy.github.io` et une entrée dans le README du profil.

## Stratégie de test

- Simulateur **et macOS** (mêmes sources de test sur les deux) : tests unitaires du Domain (fixtures + pièces synthétiques), golden files SVG/DXF,
  validation structurelle DXF, sanité PNG, `PlanSceneBuilder` (nombre/placement des entités), `RoomStore`/`RoomPackage` sur un `StorageLocation` local temporaire, `ConflictResolver` avec versions simulées.
- Appareil : checklist manuelle (précision vs mètre ruban < 2 %, chaque export ouvert dans un lecteur
  externe : Aperçu, LibreCAD/QCAD, Blender, Fichiers ; aller-retour iCloud iPhone → Mac < 1 min, repli mode avion, import `.roomscan` par AirDrop ; Mac : double-clic, ⌘P, glisser-déposer, Ouvrir avec).

## Journal des décisions

Voir §3 de la spécification (`docs/superpowers/specs/2026-09-05-3dscanner-design.md`) : D1 RoomCaptureView,
D2 SwiftUI, D3 modèle pivot, D4 écrivains 2D maison, D5 Model I/O pour OBJ (glTF en v2), D6 stockage fichiers,
D7 une pièce en v1, D8 feuille de partage, D9 unités métriques, D10 pas de dépendance SPM, D11 fr/en, D12 nommage (à confirmer),
D13 visualiseur RealityKit `ARView` (3D / 2D / AR) construit paramétriquement depuis `House`, D14 agrégat `House` + `ARSession` partagée dès la v1 (prêt pour la maison),
D15 compagnon Mac sur la base de code partagée (deux cibles, renderer Core Graphics pur, pas de scan sur Mac), D16 conteneur iCloud Drive comme stockage principal avec repli local (CloudKit écarté : n'expose aucun fichier aux apps tierces), D17 type paquet `.roomscan`,
D18 auto-update Sparkle sur Mac, D19 dépôt public + branche par phase + landing page.

## Préparation v2 (maison entière)

### Consolidation locale — 26 novembre 2026 (validation Apple en attente)

Les responsabilités communes sont maintenant portées par
`PackageReplacement.commitPrepared` (publication et rollback), `PackageCatalogue`
(lecture des métadonnées), `BackgroundWork` (annulation des tâches),
`PhotoImageProcessor` / `PhotoThumbnailCache` (images bornées), `OperationLifetime`
(exclusion des écritures vocales concurrentes) et `ScanDetailControls` (commandes
de détail). Chaque magasin conserve ses racines, migrations et conventions de
récupération. Les schémas natifs et les sessions House/Technical Room restent séparés.

La galerie House utilise des références paresseuses. Le contrôleur Studio met à
jour les seuls objets modifiés quand l'état non-objet est identique; sinon il garde
la reconstruction complète existante. Aucun nouveau moteur géométrique n'est ajouté.
Les intervalles de diagnostic, MetricKit iOS, tests de performance synthétiques et
workflow manuel préparent les mesures sans démontrer une amélioration.

Ajouts demandés : hauteurs minimale/maximale dans le CSV compatible Excel, fenêtres
affichées au centre du mur résolu, photos PDF optionnelles, six préréglages de
carrelage et orientation du bois selon le mur principal. Les champs de conception
existants sont réutilisés; la révision du générateur d'export passe à 2 et accepte
la révision 1. Les schémas de scan restent inchangés. Les deux suites Xcode, les
tests Swift et la validation appareil restent non exécutés sur Windows. Voir
`docs/QA_VALIDATION_REPORT.md` et `runChecks.md` pour les limites et contrôles restants.

Les vues sauvegardées 2D/3D partagent `SavedScanEvidence` : notes et métadonnées
photo échouent indépendamment, l'annulation est propagée et les images sont chargées
à la demande par la galerie. `RoomStore` centralise les opérations natives
`LibraryItem` de renommage/préparation d'export; les noms du catalogue restent
distincts. Le script d'inventaire de concurrence signale les sites à examiner sans
prétendre remplacer l'analyse Swift ou les tests d'exécution.

`SavedFileRevision` centralise l'identité des fichiers réguliers pour les caches
de résumés, vignettes et empreintes d'export : chemin, taille, date et identifiant
de fichier. Le remplacement atomique peut ainsi invalider un cache même à taille
et date identiques. Les contrôles de chemin, budgets et coordinations restent
chez l'appelant; il ne s'agit ni d'un hash de contenu ni d'un format persistant.

`NoteSaveWorker` centralise les écritures durables des notes sauvegardées et en
capture. Il attend la transaction indépendamment de l'annulation de la vue et
relit la destination avant d'annoncer le succès. La récupération audio vérifie
révision et octets avant de retirer la copie de secours; une révision remplacée
reste disponible et produit un conflit explicite. La récupération d'une nouvelle
note cible uniquement son ID. Les propriétaires AR/audio restent inchangés;
validation Swift et appareil en attente.

Si cible et sauvegarde de récupération coexistent, PackageReplacement conserve
les deux et refuse une nouvelle publication avec un conflit explicite. Les notes
utilisent la même primitive; le nettoyage des sessions conserve les fichiers
cachés inconnus et les copies de récupération. Les états de fin sont ordonnés et
idempotents, sans modifier les moteurs de capture, chemins hérités ou schémas natifs.

La génération d'artefacts revérifie l'identité des sources/requêtes pour la
réutilisation comme pour une nouvelle publication. L'écriture coordonnée vérifie
l'annulation avant l'index et conserve le rollback du seul nouveau fichier.
Les tests injectent des fautes sans changer les valeurs de production; fichiers
existants et schémas restent préservés. Aucune atomicité globale entre tous les
fichiers ni récupération garantie sous une seconde erreur de nettoyage n'est affirmée.

- Flux de scan v2 (fait, validation device en attente) : `ScanCoordinator(mode: .house)` conserve une seule `ARSession` entre les pièces (`RoomCaptureView(frame:arSession:)`, `stop(pauseARSession: false)`), accumule les `CapturedRoom`, puis `StructureBuilder(options: [.beautifyObjects]).capturedStructure(from:)` → `CapturedStructure` → `CapturedStructureAdapter` → `StructureInput` → `HouseBuilder` → `HousePackage.assemble` → `.housescan`. `ScanView` pilote avec « Pièce terminée » / « Pièce suivante » / « Terminer la maison » ; la barre d'outils propose « Scanner une pièce / une maison » (`ScanMode`).
- En aval : `PlanRenderer`, `PlanSceneBuilder` et tous les exporteurs itèrent sur `house.allRooms`. Une maison produit une page PDF par niveau (`PlanRenderer.pages(of:)`, pages PNG empilées) et une teinte de sol pastel par pièce (`PlanRenderer.roomPalette`, plan 2D et texture du sol 3D) ; `HouseDetailView` filtre plan, visualiseur et mesures par niveau.
- Stockage v2 (fait) : paquets `Documents/Houses/<uuid>.housescan/` (`HousePackage`, `HouseRecord`) ; `RoomStore` expose `houseRecords`, `saveHouse`, `house(for:)`, `importAny` ; `LibraryItem` (pièce | maison) pilote la bibliothèque à deux sections iOS et la barre latérale Mac ; `ExportSubject` (pièce | maison) est l'entrée unique d'`ExportService`, `ExportSheet`, `DragExportProvider` et du README d'archive. Reste : capture multi-pièces sur iPhone (`CapturedStructureAdapter`), dédoublonnage du mur mitoyen, résolution de conflits `.housescan`.
