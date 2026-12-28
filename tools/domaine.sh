#!/bin/bash
# État de braize.fr, sans rien modifier : tools/domaine.sh (tout afficher) ou tools/domaine.sh pret-site | pret-envoi | pret-boite (code 0 si prêt).
# Le journal GitHub est public : seulement des informations DNS publiques ici.
D=${DOMAINE:-braize.fr}
q() { dig +short +time=4 +tries=2 "$@" 2> /dev/null | grep -v '^;' | sort; }
site() { [ "$(curl -s -m 20 -o /dev/null -w '%{http_code}' "https://$D/api/me")" = 401 ]; }
case "$1" in
  pret-site) site; exit ;;
  # Resend : un CNAME vers rmta.net (« Forge », 2026) ou, avant, un MX vers Amazon.
  pret-envoi) q TXT "resend._domainkey.$D" @1.1.1.1 | grep -q 'p=' && { q MX "send.$D" @1.1.1.1; q CNAME "send.$D" @1.1.1.1; } | grep -qiE "amazonses|rmta\.net"; exit ;;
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
site && echo "SITE https://$D : ok" || echo "SITE https://$D : pas encore"
"$0" pret-boite && echo "BOÎTE réception OVH : ok" || echo "BOÎTE réception OVH : pas encore"
"$0" pret-envoi && echo "ENVOI Resend : enregistrements ok" || echo "ENVOI Resend : pas encore"
exit 0
