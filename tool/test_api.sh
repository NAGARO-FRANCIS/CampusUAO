#!/usr/bin/env bash
# Teste les principaux points d'accès du serveur CampusUAO.
# Usage : bash tool/test_api.sh [adresse] (par défaut
http://localhost:3000)
set -e
API="${1:-http://localhost:3000}"
echo "== 1. Santé du serveur"
curl -s "$API/health"; echo
echo "== 2. Connexion (POST /auth/login)"
LOGIN=$(curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json'
\
-d '{"email":"etudiant1@campus-uao.ci","password":"Etudiant2026"}')
TOKEN=$(echo "$LOGIN" | sed -E 's/.*"accessToken":"([^"]+)".*/\1/')
echo "$LOGIN" | cut -c1-160; echo "…"
echo "== 3. Sans jeton : 401 attendu"
curl -s -o /dev/null -w "code HTTP %{http_code}\n" "$API/announcements"
echo "== 4. Annonces, 2 par page (GET /announcements?limit=2)"
curl -s "$API/announcements?limit=2" -H "Authorization: Bearer $TOKEN" | cut
-c1-300; echo "…"
echo "== 5. Salles (GET /rooms)"
curl -s "$API/rooms" -H "Authorization: Bearer $TOKEN" | cut -c1-200; echo
"…"
echo "== 6. Mauvais mot de passe : 401 et message d'erreur"
curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json' \
-d '{"email":"etudiant1@campus-uao.ci","password":"faux"}'; echo