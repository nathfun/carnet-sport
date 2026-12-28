#!/bin/bash
# État de braize.fr, sans rien modifier : tools/domaine.sh (tout afficher) ou tools/domaine.sh pret-site | pret-envoi | pret-boite (code 0 si prêt).
# Le journal GitHub est public : seulement des informations DNS publiques ici.
D=${DOMAINE:-braize.fr}
q() { dig +short +time=4 +tries=2 "$@" 2> /dev/null | grep -v '^;' | sort; }
site() { [ "$(curl -s -m 20 -o /dev/null -w '%{http_code}' "https://$D/api/me")" = 401 ]; }
case "$1" in
  pret-site) site; exit ;;
  # L'adresse des données de l'app (domaine ajouté à la main sur le serveur Proches).
  pret-api) [ "$(curl -s -m 20 -o /dev/null -w '%{http_code}' "https://api.$D/auth/status")" = 200 ]; exit ;;
  # Resend : un CNAME vers rmta.net (« Forge », 2026) ou, avant, un MX vers Amazon.
  pret-envoi) q TXT "resend._domainkey.$D" @1.1.1.1 | grep -q 'p=' && { q MX "send.$D" @1.1.1.1; q CNAME "send.$D" @1.1.1.1; } | grep -qiE "amazonses|rmta\.net"; exit ;;
  # Google accepte-t-il l'adresse de retour de braize.fr ? GID = identifiant du projet Google. Une adresse refusée mène à sa page d'erreur.
  pret-google) [ -n "$GID" ] && L=$(curl -s -m 20 -o /dev/null -w '%{redirect_url}' -G https://accounts.google.com/o/oauth2/v2/auth --data-urlencode "client_id=$GID" --data-urlencode "redirect_uri=${2:-https://$D/api/google/retour}" -d response_type=code -d scope=openid -d state=essai) && [ -n "$L" ] && ! grep -q '/error' <<< "$L"; exit ;;
  # Apple reconnaît-il l'identifiant du site (Services ID) ? Sinon sa page contient « invalid_client » : le bouton reste caché.
  pret-apple) curl -s -m 20 "https://appleid.apple.com/auth/authorize?client_id=com.nathfun.sport.web&redirect_uri=https%3A%2F%2F$D%2Fapi%2Fapple%2Fretour&response_type=code%20id_token&response_mode=form_post&scope=name%20email&state=essai&nonce=essai" > /tmp/apple.html; [ -s /tmp/apple.html ] && ! grep -q '"errorCode"' /tmp/apple.html; exit ;;
  pret-boite) q MX "$D" @1.1.1.1 | grep -qi 'mail.ovh.net'; exit ;;
esac
NS=$(q NS "$D" @1.1.1.1 | tr '\n' ' ')
echo "DOMAINE serveurs DNS : ${NS:-aucun}"
REG=$(dig +norecurse +time=4 NS "$D" @d.nic.fr 2> /dev/null | awk '$4 == "NS" {print $5}' | sort | tr '\n' ' ')
echo "DOMAINE chez le registre : $REG"
echo "DOMAINE DNSSEC : $(q DS "$D" @1.1.1.1 | grep -q . && echo "ACTIVÉ (à couper avant de changer de serveurs DNS)" || echo coupé)"
# Les deux zones, l'ancienne (OVH) et la nouvelle (Cloudflare, CF_NS="nom1 nom2"), doivent donner les mêmes e-mails.
for S in $(printf '%s\n' ${NS%% *} ${REG%% *} ${CF_NS%% *} | sort -u); do
  for N in "MX $D" "TXT $D" "TXT _dmarc.$D" "A $D" "A www.$D" "CNAME www.$D" "MX send.$D" "TXT send.$D" "TXT resend._domainkey.$D" "CNAME ovhmo-selector-1._domainkey.$D" "CNAME ovhmo-selector-2._domainkey.$D" "TXT ovhmo-selector-1._domainkey.$D" "SRV _autodiscover._tcp.$D"; do
    echo "ZONE ${S%.} | $N : $(q $N "@$S" | cut -c1-90 | tr '\n' ' ')"
  done
done
# Ce que voient les autres : certains réseaux gardent l'ancienne adresse d'OVH (213.186.33.5) jusqu'à 48 h.
for R in 1.1.1.1 8.8.8.8 9.9.9.9 208.67.222.222; do echo "VU PAR $R : $(q A "$D" @$R | tr '\n' ' ') | NS $(q NS "$D" @$R | tr '\n' ' ') | durée $(dig +noall +answer +time=4 A "$D" @$R | awk '{print $2; exit}') s"; done
echo "ANCIENNE ZONE OVH : $(q A "$D" @dns17.ovh.net | tr '\n' ' ') | durée $(dig +noall +answer A "$D" @dns17.ovh.net | awk '{print $2; exit}') s"
echo "IPV6 : $(q AAAA "$D" @1.1.1.1 | tr '\n' ' ')"
for U in "http://$D/" "https://$D/" "https://www.$D/"; do echo "PAGE $U : $(curl -s -m 20 -o /dev/null -w '%{http_code} %{redirect_url} tls=%{ssl_verify_result}' "$U")"; done
for I in com.nathfun.sport.web com.exemple.nexiste.pas; do
  curl -s -L -m 20 -o /tmp/ap -w "APPLE $I : %{http_code} %{size_download} octets " "https://appleid.apple.com/auth/authorize?client_id=$I&redirect_uri=https%3A%2F%2F$D%2Fapi%2Fapple%2Fretour&response_type=code%20id_token&response_mode=form_post&scope=name%20email&state=essai&nonce=essai"
  grep -oE '"[A-Za-z]*([eE]rror|[cC]lient|rpName|appName|serviceName)[A-Za-z]*" *: *("[^"]{0,80}"|[a-z0-9]+)' /tmp/ap | sort -u | head -20 | tr '\n' ' '; echo; grep -c Braize /tmp/ap | sed "s/^/APPLE $I : lignes avec Braize /"
done
echo "CERTIFICAT : $(echo | openssl s_client -connect "$D:443" -servername "$D" 2> /dev/null | openssl x509 -noout -issuer -startdate 2> /dev/null | tr '\n' ' ')"
echo "ANCIEN SERVEUR OVH : http $(curl -s -m 10 -o /dev/null -w '%{http_code}' --resolve "$D:80:213.186.33.5" "http://$D/") https $(curl -s -m 10 -o /dev/null -w '%{http_code}' --resolve "$D:443:213.186.33.5" "https://$D/")"
site && echo "SITE https://$D : ok" || echo "SITE https://$D : pas encore"
"$0" pret-api && echo "API https://api.$D : ok" || echo "API https://api.$D : pas encore"
"$0" pret-google && echo "GOOGLE retour par braize.fr : accepté" || echo "GOOGLE retour par braize.fr : pas encore"
"$0" pret-google "https://$D/inventee" && echo "GOOGLE témoin : contrôle INUTILISABLE" || echo "GOOGLE témoin (adresse inventée) : bien refusée"
[ -z "$ACTUEL" ] || { "$0" pret-google "$ACTUEL" && echo "GOOGLE témoin (adresse actuelle) : bien acceptée" || echo "GOOGLE témoin (adresse actuelle) : refusée"; }
"$0" pret-boite && echo "BOÎTE réception OVH : ok" || echo "BOÎTE réception OVH : pas encore"
"$0" pret-envoi && echo "ENVOI Resend : enregistrements ok" || echo "ENVOI Resend : pas encore"
exit 0
