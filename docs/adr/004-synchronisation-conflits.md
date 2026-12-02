# ADR 004 — Synchronisation hors ligne et gestion des conflits
**Date :** séance 3 · **Statut :** accepté · **Auteurs :** groupe Les
Bâtisseurs
## Contexte
Le Wi-Fi du campus est instable. Un étudiant doit pouvoir consulter les
annonces, les salles et ses réservations,
et réserver ou annuler, même sans réseau, sans jamais perdre une action.
Plusieurs étudiants peuvent viser le même créneau : le serveur peut refuser
une réservation faite hors ligne
(`409 SLOT_TAKEN`). Une requête peut aussi aboutir sur le serveur alors que
sa réponse est perdue.
## Décision
1. **La base locale (Drift) est la source de vérité de l'interface.** Les
écrans des salles et des réservations
lisent des `Stream` de la base ; le réseau ne fait que la mettre à jour.
Exception assumée : les annonces (recherche et pagination côté serveur)
sont lues sur le réseau, et le dépôt
enregistre chaque page dans la base, qui sert de secours hors ligne
(`fromCache`, bandeau « Hors ligne »).
2. **Écriture locale d'abord.** Réserver écrit, dans une même transaction, la
réservation (statut `pending`,
identifiant `local-<uuid>`) et une opération dans la table
`pending_operations`.
3. **File ordonnée.** Les opérations sont envoyées par ordre d'insertion
(`id` auto-incrémenté). Une erreur réseau
ou serveur (5xx) arrête la synchronisation : l'ordre est conservé,
`attempts` est incrémenté.
4. **Idempotence.** Chaque opération reçoit une clé UUID **à sa création** ;
la même clé est renvoyée à chaque
tentative (`Idempotency-Key`). Si la réponse a été perdue, le serveur
renvoie la même réponse sans créer de doublon.
5. **Une synchronisation à la fois** (`Future` partagé), déclenchée : après
chaque action, au retour du réseau,
au retour de l'application au premier plan, et après la connexion.
6. **Conflits.** `409` (créneau pris) ou `422` (date passée, salle fermée) :
refus définitif. La réservation passe au
statut `conflict` avec le message du serveur, l'opération est retirée de
la file (elle ne bloque pas les suivantes),
et l'écran « Mes réservations » propose « Choisir un autre créneau »
(créneaux de la même salle, même date).
**Le serveur a toujours raison** : aucune réservation n'est forcée.
7. **Cas particuliers.** Annuler une réservation jamais envoyée la supprime
avec son opération, sans réseau.
Si l'utilisateur annule pendant l'envoi, la réservation créée est aussitôt
annulée sur le serveur.
À la déconnexion, les réservations et la file sont effacées (avertissement
si la file n'est pas vide).
## Alternatives écartées
| Option | Pourquoi pas |
|---|---|
| Réseau seul, message « Pas de connexion » | contraire à l'objectif :
l'application est inutilisable sans Wi-Fi |
| Cache en mémoire | perdu à la fermeture de l'application ; les actions hors
ligne aussi |
| `shared_preferences` pour la file | pas de transactions : une réservation
pourrait exister sans son opération |
| Clé d'idempotence créée à l'envoi | une nouvelle clé par tentative →
doublons quand une réponse est perdue |
| « Le dernier qui écrit gagne » | écraserait la réservation d'un autre
étudiant |
| Réessayer indéfiniment un 409 | bloquerait toute la file derrière une
opération qui échouera toujours |
## Conséquences
- (+) Aucune action perdue ; l'interface répond immédiatement, avec ou sans
réseau.
- (+) Pas de doublon, même en mode perturbations (réponses perdues).
- (+) Les conflits sont visibles et résolus par l'utilisateur, jamais en
silence.
- (−) Un état de plus à afficher partout (`pending`, `cancelling`,
`conflict`).
- (−) Hors ligne, la disponibilité affichée peut être ancienne : on l'indique
(« état au … », « disponibilité inconnue »).
- (−) Le schéma de la base évolue : chaque nouvelle table demande une
migration (séance 4, signalements).
