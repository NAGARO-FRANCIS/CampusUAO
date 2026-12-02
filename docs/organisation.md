# Organisation du groupe
**Groupe :** Les Bâtisseurs · **Couleur :** vert #0B6E4F
**Dépôt :** github.com/<compte>/campus-uao-batisseurs
| Membre | Rôle | Fonctionnalités | Séance 1 |
|---|---|---|---|
| A — Kouadio Yao | Réseau, sécurité, navigation | F1 Authentification, F5
Rappels | projet, go_router, redirection |
| B — Aya Traoré | Données et hors ligne | F2 Annonces, F3 Réservations |
modèles freezed, ADR, test du serveur |
Corrigé de la séance 1 — Architecture et intégration continue (Flutter)
Page 2 of 34
| C — Ibrahim Coulibaly | Matériel, qualité, CI | F4 Signalement, tests, CI |
thème, arborescence, GitHub Actions |
## Règles Git
- main protégée : fusion uniquement par pull request relue par un autre
membre.
- Une branche par tâche : s1/routeur, s1/theme, s1/ci, s1/adr.
- Messages de commit en français, à l'impératif.
## Écrans
1. Connexion / inscription 2. Annonces 3. Détail d'une annonce 4. Salles
5. Créneaux d'une salle 6. Mes réservations 7. Nouveau signalement 8.
Profil
Chaque liste prévoit 4 états : chargement, erreur avec « Réessayer », vide,
hors ligne.