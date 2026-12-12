#!/bin/bash
# identite_serveur.sh - Donne une identité propre et une adresse fixe à un clone de debian-base.
# À lancer DANS le clone (connexion : ssh -J ssir@192.168.1.27 ssir@<adresse provisoire>).
#
# Utilisation :
#   bash identite_serveur.sh dmz-nginx 192.168.51.10
#   bash identite_serveur.sh web-wp    192.168.51.20
#   bash identite_serveur.sh nas-nc    192.168.51.30
set -e

NOM=${1:?"Usage : $0 <nom> <adresse IP>"}
IP=${2:?"Usage : $0 <nom> <adresse IP>"}

sudo -v

# 1. Nom d'hôte
sudo hostnamectl set-hostname "$NOM"
sudo sed -i "s/debian-base/$NOM/" /etc/hosts

# 2. Nouvelles clés d'hôte SSH (sinon tous les clones partagent la même identité SSH)
sudo rm -f /etc/ssh/ssh_host_*
sudo dpkg-reconfigure openssh-server

# 3. Nouvel identifiant de machine
sudo truncate -s 0 /etc/machine-id
sudo rm -f /var/lib/dbus/machine-id
sudo systemd-machine-id-setup

# 4. Adresse fixe (un serveur doit avoir une adresse prévisible pour le reverse proxy et le DNAT)
sudo tee /etc/network/interfaces >/dev/null <<EOF
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

# Adresse fixe du serveur ($NOM)
allow-hotplug enp0s3
iface enp0s3 inet static
    address $IP/24
    gateway 192.168.51.1
EOF

# 5. DNS : dnsmasq du routeur
echo "nameserver 192.168.51.1" | sudo tee /etc/resolv.conf >/dev/null

echo "Identité appliquée : $NOM / $IP. Redémarrage..."
echo "Après redémarrage, revérifier /etc/resolv.conf (voir README, problème n°1)."
sudo reboot
