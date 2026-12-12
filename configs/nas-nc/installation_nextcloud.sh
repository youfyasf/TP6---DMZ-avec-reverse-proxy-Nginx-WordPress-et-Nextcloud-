#!/bin/bash
# Installation de Nextcloud sur nas-nc (192.168.51.30) - commandes utilisées pendant le TP
# Les mots de passe sont saisis au clavier (read -s) et ne figurent dans aucun fichier du dépôt.
set -e

# 1. Paquets
sudo apt update
sudo apt install -y apache2 mariadb-server libapache2-mod-php php-gd php-mysql php-curl \
  php-mbstring php-intl php-gmp php-bcmath php-xml php-zip php-apcu bzip2 curl

# 2. Mots de passe et base de données dédiée
read -s -p "Mot de passe de la base Nextcloud : " NCDBPASS; echo
read -s -p "Mot de passe de l'administrateur Nextcloud : " NCADMIN; echo
sudo mariadb -e "CREATE DATABASE nextcloud DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE USER 'ncuser'@'localhost' IDENTIFIED BY '$NCDBPASS';
GRANT ALL PRIVILEGES ON nextcloud.* TO 'ncuser'@'localhost';
FLUSH PRIVILEGES;"

# 3. Téléchargement SUR LE DISQUE (/tmp est un tmpfs en RAM sous Debian 13, trop petit)
cd /var/tmp
curl -LO https://download.nextcloud.com/server/releases/latest.tar.bz2
curl -LO https://download.nextcloud.com/server/releases/latest.tar.bz2.sha256
sha256sum -c latest.tar.bz2.sha256 --ignore-missing      # contrôle d'intégrité de l'archive
sudo tar xjf latest.tar.bz2 -C /var/www/html/
sudo mkdir -p /srv/nextcloud-data                          # données HORS du dossier web
sudo chown -R www-data:www-data /var/www/html/nextcloud /srv/nextcloud-data
rm -f latest.tar.bz2 latest.tar.bz2.sha256

# 4. Apache
sudo tee /etc/apache2/conf-available/nextcloud.conf >/dev/null <<'CONF'
<Directory /var/www/html/nextcloud/>
    Require all granted
    AllowOverride All
    Options FollowSymLinks MultiViews
</Directory>
CONF
sudo a2enconf nextcloud
sudo a2enmod rewrite headers env dir mime
sudo systemctl reload apache2

# 5. Installation et réglages derrière le reverse proxy
cd /var/www/html/nextcloud
sudo -u www-data php occ maintenance:install --database=mysql --database-name=nextcloud \
  --database-user=ncuser --database-pass="$NCDBPASS" \
  --admin-user=admin-nc --admin-pass="$NCADMIN" --data-dir=/srv/nextcloud-data
sudo -u www-data php occ config:system:set trusted_domains 1 --value=192.168.51.30
sudo -u www-data php occ config:system:set trusted_domains 2 --value=192.168.1.27
sudo -u www-data php occ config:system:set trusted_proxies 0 --value=192.168.51.10
sudo -u www-data php occ config:system:set overwrite.cli.url --value=http://192.168.1.27/nextcloud
