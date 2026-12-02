#!/usr/bin/env bash
# Séance 2 — pagination par curseur, recherche et filtre des annonces.
# Usage : bash tool/s2_annonces.sh [http://localhost:3000]
API="${1:-http://localhost:3000}"
TOKEN=$(curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json'
\
-d '{"email":"etudiant1@campus-uao.ci","password":"Etudiant2026"}' | sed -E
's/.*"accessToken":"([^"]+)".*/\1/')
get() { curl -s "$API$1" -H "Authorization: Bearer $TOKEN"; }
compte() { grep -o '"id":"ann-[0-9]*"' | wc -l; }
curseur() { sed -E 's/.*"nextCursor":(null|"([^"]*)").*/\2/'; }
echo "== Pagination : 20 annonces par page, jusqu'à nextCursor = null"
CURSOR=""; PAGE=1; : > /tmp/ids.txt
while :; do
R=$(get "/announcements?limit=20${CURSOR:+&cursor=$CURSOR}")
echo "$R" | grep -o '"id":"ann-[0-9]*"' >> /tmp/ids.txt
CURSOR=$(echo "$R" | curseur)
echo "page $PAGE : $(echo "$R" | compte) annonces nextCursor = ${CURSOR:-
null}"
[ -z "$CURSOR" ] && break; PAGE=$((PAGE+1))
done
echo "total : $(wc -l < /tmp/ids.txt) annonces, dont $(sort -u /tmp/ids.txt |
wc -l) distinctes"
echo "== Recherche q=bibliotheque (sans accent) : $(get '/announcements?
limit=50&q=bibliotheque' | compte) annonces"
echo "== Filtre category=examens : $(get '/announcements?
limit=50&category=examens' | compte) annonces"
echo "== Curseur modifié à la main :"
curl -s -w ' -> HTTP %{http_code}\n' "$API/announcements?cursor=abc" -H
"Authorization: Bearer $TOKEN"