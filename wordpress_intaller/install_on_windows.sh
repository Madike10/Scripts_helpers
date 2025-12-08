# ===========================================
# Script d'installation WordPress - Windows
# Apache + MariaDB + PHP + WordPress
# Windows 10 / 11
# ===========================================

Write-Host "=== Installation WordPress sur Windows ==="

# VARIABLES
$installDir = "C:\wordpress"
$apacheDir = "C:\Apache24"
$phpDir = "C:\php"
$dbName = "wpdb"
$dbUser = "wpuser"
$dbPass = "StrongP@ssw0rd"

# ===========================================
# 1. Télécharger Apache
# ===========================================

Write-Host "=== Téléchargement Apache ==="
Invoke-WebRequest -Uri "https://www.apachelounge.com/download/VS17/binaries/httpd-2.4.59-win64-VS17.zip" -OutFile "apache.zip"
Expand-Archive "apache.zip" -DestinationPath "C:\"
Rename-Item "C:\Apache24" $apacheDir -Force

# Ajouter service Apache
Write-Host "=== Installation du service Apache ==="
& "$apacheDir\bin\httpd.exe" -k install

# ===========================================
# 2. Télécharger PHP
# ===========================================

Write-Host "=== Installation PHP ==="
Invoke-WebRequest -Uri "https://windows.php.net/downloads/releases/php-8.3.2-Win32-vs16-x64.zip" -OutFile "php.zip"
Expand-Archive "php.zip" -DestinationPath $phpDir

Copy-Item "$phpDir\php.ini-production" "$phpDir\php.ini"
(Get-Content "$phpDir\php.ini") |
    ForEach-Object {
        $_ -replace ";extension_dir =", "extension_dir = `"$phpDir\ext`""
    } |
Set-Content "$phpDir\php.ini"

# Activer les extensions PHP nécessaires
$extensions = @("extension=mysqli", "extension=curl", "extension=gd", "extension=mbstring", "extension=xml", "extension=intl")

foreach ($ext in $extensions) {
    Add-Content "$phpDir\php.ini" $ext
}

# ===========================================
# 3. Télécharger MariaDB
# ===========================================

Write-Host "=== Installation MariaDB ==="
Invoke-WebRequest -Uri "https://downloads.mariadb.com/MariaDB/mariadb-11.3.0/winx64-packages/mariadb-11.3.0-winx64.msi" -OutFile "mariadb.msi"

Start-Process msiexec.exe -Wait -ArgumentList "/i mariadb.msi /qn SERVICENAME=MariaDB PASSWORD=$dbPass"

# Attendre que le service démarre
Start-Sleep -Seconds 5

# ===========================================
# 4. Télécharger WordPress
# ===========================================

Write-Host "=== Téléchargement WordPress ==="
Invoke-WebRequest -Uri "https://wordpress.org/latest.zip" -OutFile "wordpress.zip"
Expand-Archive "wordpress.zip" -DestinationPath $installDir

# ===========================================
# 5. Configurer wp-config.php
# ===========================================

Write-Host "=== Configuration WordPress ==="
Copy-Item "$installDir\wordpress\wp-config-sample.php" "$installDir\wordpress\wp-config.php"

(Get-Content "$installDir\wordpress\wp-config.php") |
    ForEach-Object {
        $_ -replace "database_name_here", $dbName `
           -replace "username_here", $dbUser `
           -replace "password_here", $dbPass
    } |
Set-Content "$installDir\wordpress\wp-config.php"

# Ajouter les clés secrètes WordPress
$salts = Invoke-WebRequest -Uri "https://api.wordpress.org/secret-key/1.1/salt/"

Add-Content "$installDir\wordpress\wp-config.php" $salts.Content

# ===========================================
# 6. Créer la base de données WordPress
# ===========================================

Write-Host "=== Configuration MariaDB ==="

$mysql = "C:\Program Files\MariaDB 11.3\bin\mysql.exe"

& $mysql -u root -p$dbPass -e "CREATE DATABASE $dbName;"
& $mysql -u root -p$dbPass -e "CREATE USER '$dbUser'@'localhost' IDENTIFIED BY '$dbPass';"
& $mysql -u root -p$dbPass -e "GRANT ALL PRIVILEGES ON $dbName.* TO '$dbUser'@'localhost';"
& $mysql -u root -p$dbPass -e "FLUSH PRIVILEGES;"

# ===========================================
# 7. Configurer Apache VirtualHost
# ===========================================

Write-Host "=== Configuration VirtualHost Apache ==="

$vhost = "
<VirtualHost *:80>
    DocumentRoot '$installDir/wordpress'
    <Directory '$installDir/wordpress'>
        AllowOverride All
        Require all granted
    </Directory>
</VirtualHost>
"

Set-Content "$apacheDir/conf/extra/wordpress.conf" $vhost

Add-Content "$apacheDir/conf/httpd.conf" "Include conf/extra/wordpress.conf"
Add-Content "$apacheDir/conf/httpd.conf" "LoadModule php_module '$phpDir/php8apache2_4.dll'"
Add-Content "$apacheDir/conf/httpd.conf" "PHPIniDir '$phpDir'"

# ===========================================
# 8. Redémarrer Apache
# ===========================================

Write-Host "=== Redémarrage Apache ==="
& "$apacheDir\bin\httpd.exe" -k restart

Write-Host "=== Installation terminée ==="
Write-Host "WordPress est disponible ici : http://localhost"
