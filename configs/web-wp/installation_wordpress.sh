#!/bin/bash
# Installation de WordPress sur web-wp (192.168.51.20) - commandes utilisées pendant le TP
# Les mots de passe sont saisis au clavier (read -s / --prompt) et ne figurent dans aucun fichier du dépôt.
set -e

# 1. Paquets : Apache, PHP, MariaDB
sudo apt update
sudo apt install -y apache2 mariadb-server php libapache2-mod-php php-mysql \
  php-curl php-gd php-mbstring php-xml php-zip php-intl curl

# 2. Base de données dédiée et utilisateur limité à cette base
read -s -p "Mot de passe de la base WordPress : " DBPASS; echo
sudo mariadb -e "CREATE DATABASE wordpress DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'wpuser'@'localhost' IDENTIFIED BY '$DBPASS';
GRANT ALL PRIVILEGES ON wordpress.* TO 'wpuser'@'localhost';
FLUSH PRIVILEGES;"

# 3. WP-CLI puis WordPress (fichiers appartenant à www-data)
curl -sSLo /tmp/wp-cli.phar https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
sudo install -m 755 /tmp/wp-cli.phar /usr/local/bin/wp
sudo rm -f /var/www/html/index.html
sudo chown -R www-data:www-data /var/www/html
cd /var/www/html
sudo -u www-data env WP_CLI_CACHE_DIR=/tmp/wpcache wp core download --locale=fr_FR
sudo -u www-data wp config create --dbname=wordpress --dbuser=wpuser --dbpass="$DBPASS" --locale=fr_FR
# L'URL du site est l'adresse PUBLIQUE (routeur), car WordPress n'est accédé que via le reverse proxy
sudo -u www-data wp core install --url=http://192.168.1.27 --title="WordPress SSIR G1" \
  --admin_user=admin-ssir --admin_email=admin@ssir.lan --prompt=admin_password
