#!/bin/bash
#
# Script complet d'installation WordPress sur Ubuntu 24.04
# Apache + MariaDB + PHP 8.3


set -e

echo "=== Mise à jour du système ==="
sudo apt update && sudo apt upgrade -y

echo "=== Installation des dépendances ==="
sudo apt install -y apache2 mariadb-server wget curl unzip rsync

echo "=== Installation PHP 8.3 + modules ==="
sudo apt install -y php php-cli php-fpm php-mysql php-curl php-gd php-mbstring php-xml php-zip php-intl php-imagick

echo "=== Activation des modules Apache ==="
sudo a2enmod rewrite
sudo systemctl restart apache2

# -----------------------------
# VARIABLES
# -----------------------------
WP_DIR="/var/www/wordpress"
DB_NAME="wordpress_db"
DB_USER="wp_user"
DB_PASS="Dickss@10"

echo "=== Configuration MariaDB ==="
sudo mysql <<EOF
CREATE DATABASE ${DB_NAME} CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
EOF

# -----------------------------
# INSTALLATION WORDPRESS
# -----------------------------
echo "=== Téléchargement de WordPress ==="
cd /tmp
wget https://wordpress.org/latest.zip
unzip latest.zip

echo "=== Déploiement dans ${WP_DIR} ==="
sudo mkdir -p ${WP_DIR}
sudo rsync -avP wordpress/ ${WP_DIR}/

echo "=== Configuration wp-config.php ==="
sudo cp ${WP_DIR}/wp-config-sample.php ${WP_DIR}/wp-config.php

sudo sed -i "s/database_name_here/${DB_NAME}/" ${WP_DIR}/wp-config.php
sudo sed -i "s/username_here/${DB_USER}/" ${WP_DIR}/wp-config.php
sudo sed -i "s/password_here/${DB_PASS}/" ${WP_DIR}/wp-config.php

# Ajout automatique des clés secrètes
echo "=== Ajout des clés secrètes WordPress ==="
curl -s https://api.wordpress.org/secret-key/1.1/salt/ | sudo tee -a ${WP_DIR}/wp-config.php > /dev/null

# -----------------------------
# PERMISSIONS
# -----------------------------
echo "=== Configuration des permissions ==="
sudo chown -R www-data:www-data ${WP_DIR}
sudo find ${WP_DIR} -type d -exec chmod 755 {} \;
sudo find ${WP_DIR} -type f -exec chmod 644 {} \;

# -----------------------------
# CONFIGURATION APACHE
# -----------------------------
echo "=== Configuration VirtualHost Apache ==="

VHOST="/etc/apache2/sites-available/wordpress.conf"

sudo bash -c "cat > $VHOST" <<EOF
<VirtualHost *:80>
    ServerName localhost
    DocumentRoot ${WP_DIR}

    <Directory ${WP_DIR}>
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/wordpress_error.log
    CustomLog \${APACHE_LOG_DIR}/wordpress_access.log combined
</VirtualHost>
EOF

sudo a2ensite wordpress.conf
sudo systemctl reload apache2

echo "=== Installation terminée ==="
echo "Accède à WordPress via : http://localhost"
echo "Base de données : ${DB_NAME}"
echo "Utilisateur DB  : ${DB_USER}"
echo "Mot de passe DB : ${DB_PASS}"
