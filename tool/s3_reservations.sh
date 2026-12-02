#!/usr/bin/env bash
# Séance 3 — salles, créneaux libres, réservation, « mes réservations »,
annulation.
# Usage : bash tool/s3_reservations.sh [http://localhost:3000]
API="${1:-http://localhost:3000}"; source "$(dirname "$0")/s3_commun.sh"
T=$(connexion etudiant1@campus-uao.ci); H="Authorization: Bearer $T"
echo "== 1. GET /rooms (extrait)"
curl -s "$API/rooms" -H "$H" | grep -o '"id":"[^"]*","name":"[^"]*"' | head
-4
echo "== 2. GET /rooms/salle-a101/slots?date=$JOUR"
curl -s "$API/rooms/salle-a101/slots?date=$JOUR" -H "$H" | grep -o
'{"start":"[^}]*}' | sed 's/,"bookingId":null//'
echo "== 3. POST /bookings (09:30) avec une clé d'idempotence"
CLE=$(uuid); echo "Idempotency-Key: $CLE"
R=$(curl -s -X POST "$API/bookings" -H "$H" -H 'Content-Type:
application/json' -H "Idempotency-Key: $CLE" \
-d "{\"roomId\":\"salle-a101\",\"date\":\"$JOUR\",\"slotStart\":\"09:30\"}"
-w ' -> HTTP %{http_code}')
echo "$R"; ID=$(echo "$R" | sed -E 's/.*"id":"([^"]+)".*/\1/')
echo "== 4. Le créneau 09:30 est maintenant « mine »"
curl -s "$API/rooms/salle-a101/slots?date=$JOUR" -H "$H" | grep -o
'{"start":"09:30"[^}]*}'
echo "== 5. GET /bookings/me"
appel "$API/bookings/me" -H "$H"
echo "== 6. DELETE /bookings/$ID, deux fois (idempotent : 204 les deux fois)"
appel -X DELETE "$API/bookings/$ID" -H "$H"
appel -X DELETE "$API/bookings/$ID" -H "$H"
