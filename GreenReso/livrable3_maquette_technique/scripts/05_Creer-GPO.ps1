<#
  GreenReso - Livrable 3 - Script 05
  Politique de mots de passe et strategies de groupe (GPO) prevues au livrable 1.
  Nommage des GPO : GPO_<Cible>_<Objet>. Chaque GPO est liee au plus pres des objets vises.
#>
Import-Module ActiveDirectory, GroupPolicy
$dom  = Get-ADDomain
$base = "OU=GreenReso,$($dom.DistinguishedName)"
$ouU  = "OU=Utilisateurs,$base"
$ouO  = "OU=Ordinateurs,$base"

# --- 1. Politique de mots de passe du domaine (portee par la Default Domain Policy) ---
Set-ADDefaultDomainPasswordPolicy -Identity $dom.DNSRoot -MinPasswordLength 12 -ComplexityEnabled $true `
  -PasswordHistoryCount 12 -MaxPasswordAge 365.00:00:00 -MinPasswordAge 1.00:00:00 `
  -LockoutThreshold 5 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00 -ReversibleEncryptionEnabled $false
# Politique renforcee pour les administrateurs (strategie de mot de passe affinee)
if (-not (Get-ADFineGrainedPasswordPolicy -Filter "Name -eq 'PSO_Admins'" -ErrorAction SilentlyContinue)) {
  New-ADFineGrainedPasswordPolicy -Name 'PSO_Admins' -Precedence 10 -MinPasswordLength 15 -ComplexityEnabled $true `
    -PasswordHistoryCount 24 -MaxPasswordAge 180.00:00:00 -MinPasswordAge 1.00:00:00 -LockoutThreshold 3 `
    -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00 -ReversibleEncryptionEnabled $false
  Add-ADFineGrainedPasswordPolicySubject -Identity 'PSO_Admins' -Subjects 'GG_ADMINS_SI'
}
Write-Host "Politique de mots de passe appliquee" -ForegroundColor Green

function GPO($nom, $cible, $commentaire) {
  $g = Get-GPO -Name $nom -ErrorAction SilentlyContinue
  if (-not $g) { $g = New-GPO -Name $nom -Comment $commentaire }
  if (-not ((Get-GPInheritance -Target $cible).GpoLinks | Where-Object DisplayName -eq $nom)) { New-GPLink -Name $nom -Target $cible | Out-Null }
  Write-Host "GPO $nom liee a $cible" -ForegroundColor Green
}
function Reg($gpo, $cle, $nom, $type, $val) { Set-GPRegistryValue -Name $gpo -Key $cle -ValueName $nom -Type $type -Value $val | Out-Null }

# --- 2. GPO_Postes_Securite (OU Ordinateurs) : supports amovibles, veille, pare-feu ---
$g = 'GPO_Postes_Securite'
GPO $g $ouO 'Blocage des cles USB, mise en veille, pare-feu Windows actif'
Reg $g 'HKLM\Software\Policies\Microsoft\Windows\RemovableStorageDevices' 'Deny_All' DWord 1                 # interdit lecture/ecriture sur tout support amovible
Reg $g 'HKLM\Software\Policies\Microsoft\Power\PowerSettings\29F6C1DB-86DA-48C5-9FDB-F2B67B1F44DA' 'ACSettingIndex' DWord 1800   # veille apres 30 min (secteur)
Reg $g 'HKLM\Software\Policies\Microsoft\Power\PowerSettings\29F6C1DB-86DA-48C5-9FDB-F2B67B1F44DA' 'DCSettingIndex' DWord 900    # veille apres 15 min (batterie)
Reg $g 'HKLM\Software\Policies\Microsoft\Power\PowerSettings\3C0BC021-C8A8-4E07-A973-6B14CBCB2B7E' 'ACSettingIndex' DWord 600    # ecran eteint apres 10 min
Reg $g 'HKLM\Software\Policies\Microsoft\WindowsFirewall\DomainProfile' 'EnableFirewall' DWord 1
Reg $g 'HKLM\Software\Policies\Microsoft\WindowsFirewall\PrivateProfile' 'EnableFirewall' DWord 1
Reg $g 'HKLM\Software\Policies\Microsoft\WindowsFirewall\PublicProfile' 'EnableFirewall' DWord 1
Reg $g 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System' 'InactivityTimeoutSecs' DWord 600   # verrouillage de session apres 10 min
Reg $g 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System' 'DontDisplayLastUserName' DWord 1

# --- 3. GPO_Utilisateurs_Standard (OU Utilisateurs) : reglages systeme, economiseur verrouille ---
$g = 'GPO_Utilisateurs_Standard'
GPO $g $ouU 'Panneau de configuration et registre bloques, ecran verrouille, impression sobre'
Reg $g 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoControlPanel' DWord 1         # pas d'acces aux reglages systeme
Reg $g 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System' 'DisableRegistryTools' DWord 1      # pas d'editeur du registre
Reg $g 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop' 'ScreenSaveActive' String '1'
Reg $g 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop' 'ScreenSaverIsSecure' String '1'
Reg $g 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop' 'ScreenSaveTimeOut' String '600'
Reg $g 'HKCU\Software\Policies\Microsoft\Windows NT\Printers' 'DefaultPrintDuplex' DWord 1                  # recto verso par defaut (sobriete)

# --- 4. GPO_Services_Restreints (OU RH, Comptabilite, Direction) : donnees sensibles, invite de commandes bloquee ---
$g = 'GPO_Services_Restreints'
foreach ($s in 'Direction','RH','Comptabilite') { GPO $g "OU=$s,$ouU" 'Protections supplementaires pour les services manipulant des donnees sensibles' }
Reg $g 'HKCU\Software\Policies\Microsoft\Windows\System' 'DisableCMD' DWord 2                              # invite de commandes bloquee (scripts autorises)

# --- 5. Script de connexion : lecteurs reseau T: (COMMUN), S: (service), H: (PERSO) ---
$netlogon = "C:\Windows\SYSVOL\sysvol\$($dom.DNSRoot)\scripts"
Copy-Item (Join-Path $PSScriptRoot 'connexion.bat') $netlogon -Force
Write-Host "Script de connexion copie dans NETLOGON" -ForegroundColor Green

Get-GPO -All | Sort-Object DisplayName | Format-Table DisplayName, GpoStatus, ModificationTime -AutoSize
