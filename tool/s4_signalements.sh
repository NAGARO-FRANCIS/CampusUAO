#!/usr/bin/env bash
# Séance 4 — signalement multipart (photo + position), idempotence, 413, 422,
changement de statut.
# Usage : bash tool/s4_signalements.sh [http://localhost:3000]
API="${1:-http://localhost:3000}"; source "$(dirname "$0")/s3_commun.sh"
PHOTO="$(dirname "$0")/photo_test.jpg"
T=$(connexion etudiant1@campus-uao.ci); H="Authorization: Bearer $T"
signaler() { # signaler <clé> [options curl supplémentaires…]
local cle="$1"; shift
curl -s -i -X POST "$API/incidents" -H "$H" -H "Idempotency-Key: $cle" \
-F category=climatisation -F "description=Climatisation en panne en salle
A101." \
-F latitude=7.69121 -F longitude=-5.02983 "$@" \
| grep -E '^HTTP/|^Idempotent-Replayed|^\{' | tr -d '\r'
}
echo "== 1. Photo de test : $(wc -c < "$PHOTO") octets (limite du serveur :
500 Ko = 512000 octets)"
CLE=$(uuid)
echo "== 2. POST /incidents en multipart (photo JPEG + position),
Idempotency-Key: $CLE"
R=$(signaler "$CLE" -F "photo=@$PHOTO;type=image/jpeg"); echo "$R"
URL=$(echo "$R" | grep -o '"photoUrl":"[^"]*"' | head -1 | cut -d'"' -f4)
ID=$(echo "$R" | grep -o '"id":"inc-[^"]*"' | head -1 | cut -d'"' -f4)
echo "== 3. Même opération rejouée (réponse perdue) : même signalement, pas
de doublon"
signaler "$CLE" -F "photo=@$PHOTO;type=image/jpeg"
echo "== 4. La photo est servie par le serveur : GET $URL"
curl -s -o /dev/null -w "HTTP %{http_code}, %{size_download} octets, %
{content_type}\n" "$API$URL"
echo "== 5. Photo trop lourde (600 Ko) : 413, refus définitif"
head -c 614400 /dev/urandom > /tmp/grosse_photo.jpg
signaler "$(uuid)" -F "photo=@/tmp/grosse_photo.jpg;type=image/jpeg"
echo "== 6. Photo envoyée sans type image (application/octet-stream) : 422"
cp "$PHOTO" /tmp/photo_sans_extension
signaler "$(uuid)" -F "photo=@/tmp/photo_sans_extension"
echo "== 7. L'administrateur passe le signalement « en cours »"
A=$(curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json' \
-d '{"email":"admin@campus-uao.ci","password":"Admin2026"}' | sed -E's/.*"accessToken":"([^"]+)".*/\1/')
curl -s -X PATCH "$API/incidents/$ID" -H "Authorization: Bearer $A" -H
'Content-Type: application/json' \
-d '{"status":"en_cours"}' -w ' -> HTTP %{http_code}\n'
echo "== 8. GET /incidents/me : ce que « Mes signalements » rafraîchit"
curl -s "$API/incidents/me" -H "$H" | grep -o '"id":"inc-[^"]*"
[^}]*"status":"[^"]*"' | sed -E 's/"description":"[^"]*",//' | head -3