# ADR 001 — Gestion d'état avec Riverpod
**Date :** séance 1 · **Statut :** accepté · **Auteurs :** groupe Les
Bâtisseurs
## Contexte
L'application partage un état entre plusieurs écrans (la session, puis les
annonces,
les réservations, l'état du réseau). Cet état est souvent asynchrone
(chargement, erreur,
données) et doit pouvoir être remplacé par un faux dans les tests.
## Décision
Nous utilisons flutter_riverpod 3 :
- Provider pour injecter les objets sans état (routeur, puis client réseau et
dépôts) ;
- Notifier pour un état modifiable synchrone (la session simulée de la séance
1) ;
- AsyncNotifier + AsyncValue pour un état chargé depuis le réseau (dès la
séance 2) ;
- ProviderScope(overrides: [...]) pour remplacer un dépôt par un faux dans
les tests.
## Alternatives écartées
| Option | Pourquoi pas
|
|---------------|------------------------------------------------------------
------------|
| setState seul | état enfermé dans un widget, impossible à partager entre
onglets |
| provider | dépend du BuildContext, erreurs détectées à l'exécution
seulement |
| flutter_bloc | beaucoup de code (événements, états) pour 20 h de projet
|
## Conséquences
- (+) Un état accessible de partout, sans BuildContext (le routeur lit la
session).
- (+) AsyncValue oblige à traiter chargement, erreur et données.
- (−) Concepts à apprendre (ref.watch / ref.read / ref.listen) ;
règle : watch dans build, read dans les actions.
- (−) Riverpod 3 réessaie automatiquement un provider en erreur : à
désactiver
quand l'écran propose « Réessayer » (séance 2).
