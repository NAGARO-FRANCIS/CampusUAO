# ADR 002 — Organisation du code par fonctionnalité, en trois couches
**Date :** séance 1 · **Statut :** accepté · **Auteurs :** groupe Les
Bâtisseurs
## Contexte
Trois développeurs travaillent en parallèle sur cinq fonctionnalités. Il faut
limiter
les conflits Git et pouvoir tester la logique métier sans téléphone.
## Décision
1. Un dossier par fonctionnalité dans lib/features/ (auth, announcements,
bookings,
incidents, profile) ; ce qui est partagé va dans lib/core/ (thème,
routeur,
widgets communs, puis réseau et base).
2. Dans chaque fonctionnalité, trois couches :
- domain/ : modèles et règles, aucun import Flutter, dio ni drift ;
- data/ : dépôts (API, base locale) — à partir de la séance 2 ;
- presentation/ : écrans, widgets, notifiers.
Dépendances autorisées : presentation → domain, data → domain ; jamais
l'inverse.
3. Les fichiers générés (*.g.dart, *.freezed.dart) ne sont pas commités : ils
sont
produits par dart run build_runner build, en local et dans la CI.
4. Les tests reproduisent l'arborescence de lib/ dans test/.
## Alternatives écartées
- Organisation par couche (lib/screens, lib/models, lib/services) : tout le
groupe
modifie les mêmes dossiers, une fonctionnalité est dispersée.
- Commiter le code généré : des milliers de lignes dans chaque pull request
et des
conflits sur des fichiers que personne n'écrit.
## Conséquences
- (+) Chaque membre travaille surtout dans « sa » fonctionnalité.
- (+) Le domaine se teste en millisecondes, sans émulateur.
- (−) Après chaque git pull qui modifie un modèle, il faut relancer
build_runner.
