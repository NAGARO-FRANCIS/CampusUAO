#!/usr/bin/env bash
# Séance 2 — 12 requêtes avec le mode perturbations activé : latence et
erreurs 500.
# Usage : SERVEUR=~/campus-uao-api bash tool/s2_perturbations.sh
[http://localhost:3000]
API="${1:-http://localhost:3000}"
SERVEUR="${SERVEUR:-$HOME/campus-uao-api}"
node "$SERVEUR/enseignant.js" perturbations on
TOKEN=$(curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json'
\
-d '{"email":"etudiant1@campus-uao.ci","password":"Etudiant2026"}' | sed -E
's/.*"accessToken":"([^"]+)".*/\1/')
for i in $(seq 1 12); do
curl -s -o /dev/null -w "requête $i : HTTP %{http_code} en %{time_total}
s\n" \
"$API/announcements?limit=5" -H "Authorization: Bearer $TOKEN"
done
node "$SERVEUR/enseignant.js" perturbations off