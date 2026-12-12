<#
test_acces_dmz.ps1 - Valide la matrice de flux du TP6 depuis un poste de la salle (PC Windows).

Accès AUTORISES : le reverse proxy, via l'adresse publique du routeur (DNAT, port 80).
Accès INTERDITS : les serveurs internes et les ports autres que 80, en accès direct.

Sans route vers 192.168.51.0/24, les accès directs échouent déjà par absence de routage.
L'option -AvecRoute simule un attaquant qui ajoute cette route : le refus prouve alors
que c'est bien le FILTRAGE du routeur (politique FORWARD DROP) qui bloque.
-AvecRoute nécessite une console PowerShell lancée en administrateur.

Utilisation :
  Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
  .\test_acces_dmz.ps1
  .\test_acces_dmz.ps1 -AvecRoute
#>
[CmdletBinding()]
param(
    [string]$Routeur = '192.168.1.27',
    [switch]$AvecRoute
)

function Test-Tcp([string]$Ip, [int]$Port, [int]$DelaiMs = 3000) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $tache = $client.ConnectAsync($Ip, $Port)
        return ($tache.Wait($DelaiMs) -and $client.Connected)
    }
    catch { return $false }
    finally { $client.Close() }
}

function Test-Http([string]$Url) {
    $code = & curl.exe -s -o NUL -w "%{http_code}" -m 5 $Url
    return ($code -eq '200')
}

if ($AvecRoute) {
    Write-Host "Ajout de la route 192.168.51.0/24 via $Routeur (simulation d'attaquant)..."
    route add 192.168.51.0 mask 255.255.255.0 $Routeur | Out-Null
}

$tests = @(
    @{ Flux = 'Salle -> proxy /ping (via routeur)';            Type = 'HTTP'; Cible = "http://$Routeur/ping";                  Attendu = 'Autorise' }
    @{ Flux = 'Salle -> WordPress (via proxy)';                 Type = 'HTTP'; Cible = "http://$Routeur/ssir.html";             Attendu = 'Autorise' }
    @{ Flux = 'Salle -> Nextcloud (via proxy)';                 Type = 'HTTP'; Cible = "http://$Routeur/nextcloud/status.php";  Attendu = 'Autorise' }
    @{ Flux = 'Salle -> WordPress direct 192.168.51.20:80';     Type = 'TCP';  Cible = '192.168.51.20:80';                      Attendu = 'Interdit' }
    @{ Flux = 'Salle -> Nextcloud direct 192.168.51.30:80';     Type = 'TCP';  Cible = '192.168.51.30:80';                      Attendu = 'Interdit' }
    @{ Flux = 'Salle -> SSH Nextcloud 192.168.51.30:22';        Type = 'TCP';  Cible = '192.168.51.30:22';                      Attendu = 'Interdit' }
    @{ Flux = 'Salle -> SSH proxy 192.168.51.10:22';            Type = 'TCP';  Cible = '192.168.51.10:22';                      Attendu = 'Interdit' }
    @{ Flux = 'Salle -> MariaDB WordPress 192.168.51.20:3306';  Type = 'TCP';  Cible = '192.168.51.20:3306';                    Attendu = 'Interdit' }
)

$resultats = foreach ($t in $tests) {
    if ($t.Type -eq 'HTTP') { $ok = Test-Http $t.Cible }
    else {
        $ip, $port = $t.Cible -split ':'
        $ok = Test-Tcp $ip ([int]$port)
    }
    $obtenu = if ($ok) { 'Autorise' } else { 'Interdit' }
    [PSCustomObject]@{
        Flux     = $t.Flux
        Attendu  = $t.Attendu
        Obtenu   = $obtenu
        Conforme = if ($obtenu -eq $t.Attendu) { 'OUI' } else { 'NON' }
    }
}

if ($AvecRoute) {
    route delete 192.168.51.0 | Out-Null
    Write-Host "Route 192.168.51.0/24 supprimee."
}

Write-Host ""
Write-Host ("Matrice de flux TP6 - {0} - route vers le LAN : {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $(if ($AvecRoute) { 'OUI' } else { 'NON' }))
$resultats | Format-Table -AutoSize
$nonConformes = @($resultats | Where-Object { $_.Conforme -eq 'NON' }).Count
if ($nonConformes -eq 0) { Write-Host "Tous les flux sont conformes a la politique." }
else { Write-Host "$nonConformes flux non conforme(s)." }
