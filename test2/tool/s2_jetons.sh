#!/usr/bin/env bash
# Séance 2 — cycle de vie des jetons, joué avec curl contre le serveur
CampusUAO.
# Usage : SERVEUR=~/campus-uao-api bash tool/s2_jetons.sh
[http://localhost:3000]
API="${1:-http://localhost:3000}"
SERVEUR="${SERVEUR:-$HOME/campus-uao-api}"
champ() { sed -E "s/.*\"$1\":\"([^\"]+)\".*/\1/"; } # extrait un
champ texte du JSON
appel() { curl -s -w ' -> HTTP %{http_code}\n' "$@"; } # affiche le
corps puis le code HTTP
echo "== 1. Connexion"
R=$(curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json' \
-d '{"email":"etudiant1@campus-uao.ci","password":"Etudiant2026"}')
A1=$(echo "$R" | champ accessToken); R1=$(echo "$R" | champ refreshToken)
echo "accessToken = ${A1:0:24}… refreshToken = ${R1:0:12}…"
echo "== 2. GET /users/me avec le jeton d'accès"
appel "$API/users/me" -H "Authorization: Bearer $A1"
echo "== 3. L'enseignant fait expirer tous les jetons"
node "$SERVEUR/enseignant.js" expirer
echo "== 4. Même requête, même jeton : refusée"
appel "$API/users/me" -H "Authorization: Bearer $A1"
echo "== 5. Renouvellement avec le jeton de renouvellement R1"
R=$(curl -s -X POST "$API/auth/refresh" -H 'Content-Type: application/json' -
d "{\"refreshToken\":\"$R1\"}")
A2=$(echo "$R" | champ accessToken); R2=$(echo "$R" | champ refreshToken)
echo "nouveaux jetons : accessToken = ${A2:0:24}… refreshToken =
${R2:0:12}…"
echo "== 6. La requête rejouée avec le nouveau jeton passe"
appel "$API/users/me" -H "Authorization: Bearer $A2"
echo "== 7. Un 2e renouvellement avec R1 (déjà utilisé) : rotation stricte"
appel -X POST "$API/auth/refresh" -H 'Content-Type: application/json' -d "
{\"refreshToken\":\"$R1\"}"
echo "== 8. Conséquence : R2, pourtant neuf, est révoqué lui aussi"
appel -X POST "$API/auth/refresh" -H 'Content-Type: application/json' -d "
{\"refreshToken\":\"$R2\"}"