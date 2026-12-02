#!/usr/bin/env bash
# Séance 3 — le conflit de la démo : l'enseignant prend le créneau pendant
que l'étudiant est hors ligne.
# Usage : SERVEUR=~/campus-uao-api bash tool/s3_conflit.sh
[http://localhost:3000]
API="${1:-http://localhost:3000}"; source "$(dirname "$0")/s3_commun.sh"
T=$(connexion etudiant1@campus-uao.ci); H="Authorization: Bearer $T"
echo "== 1. (téléphone en mode avion) l'étudiant réserve labo-info1 le $JOUR
à 13:30 : opération en file"
echo "== 2. Pendant ce temps, l'enseignant prend ce créneau"
node "$SERVEUR/enseignant.js" reserver labo-info1 "$JOUR" 13:30
echo "== 3. Retour du réseau : la file envoie l'opération"
appel -X POST "$API/bookings" -H "$H" -H 'Content-Type: application/json' -H
"Idempotency-Key: $(uuid)" \
-d "{\"roomId\":\"labo-info1\",\"date\":\"$JOUR\",\"slotStart\":\"13:30\"}"
echo "== 4. Pour « Choisir un autre créneau » : les créneaux de la même
salle, même date"
curl -s "$API/rooms/labo-info1/slots?date=$JOUR" -H "$H" | grep -o
'{"start":"[^}]*}' | sed 's/,"bookingId":null//'
