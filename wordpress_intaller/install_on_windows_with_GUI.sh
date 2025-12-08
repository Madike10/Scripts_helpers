Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

#---------------------------------------------
# WINDOW
#---------------------------------------------
$form = New-Object System.Windows.Forms.Form
$form.Text = "WordPress Installer for Windows"
$form.Size = New-Object System.Drawing.Size(600,500)
$form.StartPosition = "CenterScreen"

$font = New-Object System.Drawing.Font("Segoe UI",10)

#---------------------------------------------
# LABELS & TEXTBOXES
#---------------------------------------------
$labels = @(
    "Dossier d'installation",
    "Nom base de données",
    "Utilisateur DB",
    "Mot de passe DB"
)

$defaults = @(
    "C:\wordpress",
    "wpdb",
    "wpuser",
    "StrongP@ssw0rd"
)

$boxes = @()

for ($i=0; $i -lt $labels.Length; $i++) {

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = $labels[$i]
    $lbl.Left = 20
    $lbl.Top = 20 + ($i * 60)
    $lbl.Width = 180
    $lbl.Font = $font
    $form.Controls.Add($lbl)

    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Left = 220
    $txt.Top = 20 + ($i * 60)
    $txt.Width = 330
    $txt.Font = $font
    $txt.Text = $defaults[$i]
    $boxes += $txt
    $form.Controls.Add($txt)
}

#---------------------------------------------
# INSTALL BUTTON
#---------------------------------------------
$installBtn = New-Object System.Windows.Forms.Button
$installBtn.Text = "Installer WordPress"
$installBtn.Font = $font
$installBtn.Width = 200
$installBtn.Height = 40
$installBtn.Left = 180
$installBtn.Top = 300
$form.Controls.Add($installBtn)

#---------------------------------------------
# STATUS TEXT
#---------------------------------------------
$status = New-Object System.Windows.Forms.Label
$status.Left = 20
$status.Top = 360
$status.Width = 550
$status.Height = 80
$status.Font = New-Object System.Drawing.Font("Segoe UI",9)
$status.ForeColor = "Blue"
$form.Controls.Add($status)


#---------------------------------------------
# BUTTON ACTION
#---------------------------------------------
$installBtn.Add_Click({

    $installDir = $boxes[0].Text
    $dbName     = $boxes[1].Text
    $dbUser     = $boxes[2].Text
    $dbPass     = $boxes[3].Text

    $status.Text = "Téléchargement Apache…"

    #---------------------------------------------
    # INSTALL APACHE
    #---------------------------------------------
    $apacheZip = "$env:TEMP\apache.zip"
    Invoke-WebRequest "https://www.apachelounge.com/download/VS17/binaries/httpd-2.4.59-win64-VS17.zip" -OutFile $apacheZip -UseBasicParsing
    Expand-Archive $apacheZip -DestinationPath "C:\" -Force

    $apacheDir = "C:\Apache24"

    & "$apacheDir\bin\httpd.exe" -k install

    $status.Text = "Apache installé…"

    #---------------------------------------------
    # INSTALL PHP
    #---------------------------------------------
    $status.Text = "Installation PHP…"

    $phpZip = "$env:TEMP\php.zip"
    Invoke-WebRequest "https://windows.php.net/downloads/releases/php-8.3.2-Win32-vs16-x64.zip" -OutFile $phpZip -UseBasicParsing

    $phpDir = "C:\php"
    Expand-Archive $phpZip -DestinationPath $phpDir

    Copy-Item "$phpDir\php.ini-production" "$phpDir\php.ini"

    Add-Content "$phpDir\php.ini" "extension=mysqli"
    Add-Content "$phpDir\php.ini" "extension=curl"
    Add-Content "$phpDir\php.ini" "extension=gd"
    Add-Content "$phpDir\php.ini" "extension=mbstring"
    Add-Content "$phpDir\php.ini" "extension=xml"
    Add-Content "$phpDir\php.ini" "extension=intl"

    $status.Text = "PHP configuré…"

    #---------------------------------------------
    # INSTALL MARIADB
    #---------------------------------------------
    $status.Text = "Installation MariaDB…"

    $mariaMsi = "$env:TEMP\mariadb.msi"
    Invoke-WebRequest "https://downloads.mariadb.com/MariaDB/mariadb-11.3.0/winx64-packages/mariadb-11.3.0-winx64.msi" -OutFile $mariaMsi -UseBasicParsing

    Start-Process msiexec.exe -Wait -ArgumentList "/i `"$mariaMsi`" /qn SERVICENAME=MariaDB PASSWORD=$dbPass"

    Start-Sleep -Seconds 5

    #---------------------------------------------
    # WORDPRESS
    #---------------------------------------------
    $status.Text = "Téléchargement WordPress…"

    Invoke-WebRequest "https://wordpress.org/latest.zip" -OutFile "$env:TEMP\wp.zip"
    Expand-Archive "$env:TEMP\wp.zip" -DestinationPath $installDir

    Copy-Item "$installDir\wordpress\wp-config-sample.php" "$installDir\wordpress\wp-config.php"

    # Update wp-config
    (Get-Content "$installDir\wordpress\wp-config.php") |
        ForEach-Object {
            $_ -replace "database_name_here", $dbName `
               -replace "username_here", $dbUser `
               -replace "password_here", $dbPass
        } |
    Set-Content "$installDir\wordpress\wp-config.php"

    $salts = Invoke-WebRequest -Uri "https://api.wordpress.org/secret-key/1.1/salt/"
    Add-Content "$installDir\wordpress\wp-config.php" $salts.Content

    #---------------------------------------------
    # DB CONFIGURATION
    #---------------------------------------------
    $status.Text = "Configuration base de données…"

    $mysql = "C:\Program Files\MariaDB 11.3\bin\mysql.exe"

    & $mysql -u root -p$dbPass -e "CREATE DATABASE IF NOT EXISTS $dbName;"
    & $mysql -u root -p$dbPass -e "CREATE USER '$dbUser'@'localhost' IDENTIFIED BY '$dbPass';"
    & $mysql -u root -p$dbPass -e "GRANT ALL PRIVILEGES ON $dbName.* TO '$dbUser'@'localhost';"
    & $mysql -u root -p$dbPass -e "FLUSH PRIVILEGES;"

    #---------------------------------------------
    # CONFIG APACHE VHOST
    #---------------------------------------------
    $status.Text = "Configuration Apache…"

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

    & "$apacheDir\bin\httpd.exe" -k restart

    #---------------------------------------------
    # DONE
    #---------------------------------------------
    $status.ForeColor = "Green"
    $status.Text = "Installation terminée ! Ouvre http://localhost"
    Start-Process "http://localhost"
})

#---------------------------------------------
# RUN GUI
#---------------------------------------------
$form.ShowDialog()
