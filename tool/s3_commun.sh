# Fonctions communes aux scripts de la séance 3 (chargé par « source »).
API="${API:-http://localhost:3000}"
SERVEUR="${SERVEUR:-$HOME/campus-uao-api}"
# Jour ouvré dans 2 jours au moins (les salles sont fermées le dimanche).
JOUR=$(date -d '+2 days' +%F); [ "$(date -d "$JOUR" +%u)" = 7 ] &&
JOUR=$(date -d '+3 days' +%F)
connexion() { # connexion <email> -> affiche le jeton d'accès
curl -s -X POST "$API/auth/login" -H 'Content-Type: application/json' \
-d "{\"email\":\"$1\",\"password\":\"Etudiant2026\"}" | sed -E
's/.*"accessToken":"([^"]+)".*/\1/'
}
appel() { curl -s -w ' -> HTTP %{http_code}\n' "$@"; echo; }
uuid() { cat /proc/sys/kernel/random/uuid 2>/dev/null || python3 -c 'import
uuid;print(uuid.uuid4())' 2>/dev/null || date +%s%N; }
