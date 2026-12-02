#!/usr/bin/env bash
# Séance 2 — les formats d'erreur que toFailure() doit traduire.
# Usage : bash tool/s2_erreurs.sh [http://localhost:3000]
API="${1:-http://localhost:3000}"
post() { curl -s -w ' -> HTTP %{http_code}\n' -X POST "$API$1" -H 'ContentType: application/json' -d "$2"; }
echo "== 422 : inscription invalide (ValidationFailure, un message par
champ)"
post /auth/register '{"email":"pas-unemail","password":"court","fullName":""}'
echo "== 409 : e-mail déjà utilisé (ConflictFailure, code EMAIL_TAKEN)"
post /auth/register '{"email":"etudiant1@campusuao.ci","password":"Motdepasse1","fullName":"Awa Koné"}'
echo "== 401 : mauvais mot de passe (UnauthorizedFailure, pas de
renouvellement)"
post /auth/login '{"email":"etudiant1@campus-uao.ci","password":"faux"}'
echo "== Serveur arrêté : aucune réponse (NetworkFailure)"
curl -s -m 3 -w ' -> HTTP %{http_code}\n' "http://localhost:3999/health" ||
echo "curl : connexion refusée (code $?)"
