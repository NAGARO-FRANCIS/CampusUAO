#!/usr/bin/env bash
# Séance 3 — la clé d'idempotence : une requête rejouée ne crée pas de
doublon.
# Usage : bash tool/s3_idempotence.sh [http://localhost:3000]
API="${1:-http://localhost:3000}"; source "$(dirname "$0")/s3_commun.sh"
T=$(connexion etudiant1@campus-uao.ci); H="Authorization: Bearer $T"
CORPS="{\"roomId\":\"sallea102\",\"date\":\"$JOUR\",\"slotStart\":\"11:30\"}"
CLE=$(uuid)
post() { curl -s -i -X POST "$API/bookings" -H "$H" -H 'Content-Type:
application/json' "$@" \
| grep -E '^HTTP/|^Idempotent-Replayed|^\{' | tr -d '\r'; }
echo "== 1. Première tentative (clé $CLE)"
post -H "Idempotency-Key: $CLE" -d "$CORPS"
echo "== 2. La réponse a été « perdue » : l'application renvoie la MÊME
opération, avec la MÊME clé"
post -H "Idempotency-Key: $CLE" -d "$CORPS"
echo "== 3. Une réservation, pas deux :"
curl -s "$API/bookings/me" -H "$H" | grep -o "\"id\":\"bk-
[^\"]*\",\"roomId\":\"salle-a102\"[^}]*\"slotStart\":\"11:30\"" | wc -l
echo "== 4. Même clé, autre contenu : refusé"
post -H "Idempotency-Key: $CLE" -d "{\"roomId\":\"sallea102\",\"date\":\"$JOUR\",\"slotStart\":\"13:30\"}"
echo "== 5. Sans clé : refusé"
post -d "$CORPS"
