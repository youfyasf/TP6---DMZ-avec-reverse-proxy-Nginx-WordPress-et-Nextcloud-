#!/usr/bin/env bash
# collecte_preuves_tp6.sh - Rassemble les journaux et l'état du filtrage du routeur pour le TP6.
# À lancer sur rt-ssir :  bash collecte_preuves_tp6.sh
# Produit : ~/preuves-tp6-rt-ssir-<date>.tar.gz

set -u
DATE=$(date +%Y%m%d-%H%M)
DOSSIER="$HOME/preuves-tp6-rt-ssir-$DATE"
mkdir -p "$DOSSIER"

capture() {   # $1 = fichier, reste = commande
  local f="$DOSSIER/$1"; shift
  { echo "\$ $*"; echo; "$@" 2>&1; } > "$f"
}

echo "Collecte dans $DOSSIER ..."
capture 01_services.txt          systemctl is-active nat-ssir dnsmasq
capture 02_forward.txt           sudo iptables -L FORWARD -n -v --line-numbers
capture 03_nat.txt               sudo iptables -t nat -L -n -v --line-numbers
capture 04_regles_iptables.txt   sudo iptables-save
capture 05_refus_fwd_drop.txt    bash -c "sudo journalctl -k --no-pager | grep FWD-DROP | tail -n 50"
capture 06_script_filtrage.txt   cat /usr/local/sbin/nat-ssir.sh
capture 07_proxy_ping.txt        curl -s http://192.168.51.10/ping
capture 08_proxy_wordpress.txt   bash -c 'curl -s -H "Host: 192.168.1.27" http://192.168.51.10/ | grep -i "<title>"'
capture 09_proxy_nextcloud.txt   curl -s -H "Host: 192.168.1.27" http://192.168.51.10/nextcloud/status.php

tar czf "$DOSSIER.tar.gz" -C "$HOME" "$(basename "$DOSSIER")"
echo "Archive créée : $DOSSIER.tar.gz"
