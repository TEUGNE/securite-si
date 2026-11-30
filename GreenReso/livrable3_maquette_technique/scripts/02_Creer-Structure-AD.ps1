<#
  GreenReso - Livrable 3 - Script 02
  Cree l'organisation de l'Active Directory : unites d'organisation (OU), groupes de securite (modele AGDLP)
  et delegation aux RH. Le script est idempotent : il peut etre relance sans erreur.

  Arborescence creee sous greenreso.local :
    GreenReso
     +- Utilisateurs   -> Direction, RH, Comptabilite, Commercial, Support   (une OU par service)
     +- Ordinateurs    -> NTE, ST2, ST3, Legacy                              (une OU par site + Windows 8 isoles)
     +- Serveurs
     +- Groupes        -> Globaux (GG_ : un par service), Ressources (DL_ : un par partage et par droit)
     +- Administration (comptes adm- a privileges, separes des comptes de tous les jours)
     +- Desactives     (comptes des collaborateurs partis)
#>
Import-Module ActiveDirectory
$dom  = (Get-ADDomain).DistinguishedName      # DC=greenreso,DC=local
$base = "OU=GreenReso,$dom"

function New-OU($name, $path, $desc) {
  if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$name'" -SearchBase $path -SearchScope OneLevel -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name $name -Path $path -Description $desc -ProtectedFromAccidentalDeletion $true
    Write-Host "OU creee : $name" -ForegroundColor Green
  }
}
function New-Grp($name, $scope, $path, $desc) {
  if (-not (Get-ADGroup -Filter "Name -eq '$name'" -ErrorAction SilentlyContinue)) {
    New-ADGroup -Name $name -SamAccountName $name -GroupScope $scope -GroupCategory Security -Path $path -Description $desc
    Write-Host "Groupe cree : $name" -ForegroundColor Green
  }
}

# --- 1. Unites d'organisation ---
New-OU 'GreenReso' $dom 'Racine de l''organisation GreenReso'
foreach ($o in @(
  @('Utilisateurs','Comptes des collaborateurs, une OU par service'),
  @('Ordinateurs','Postes de travail, une OU par site'),
  @('Serveurs','Serveurs membres du domaine'),
  @('Groupes','Groupes de securite AGDLP'),
  @('Administration','Comptes a privileges (adm-)'),
  @('Desactives','Comptes des collaborateurs partis, conserves 90 jours'))) { New-OU $o[0] $base $o[1] }

$services = [ordered]@{ Direction='DIRECTION'; RH='RH'; Comptabilite='COMPTABILITE'; Commercial='COMMERCIAL'; Support='SUPPORT' }
foreach ($s in $services.Keys) { New-OU $s "OU=Utilisateurs,$base" "Collaborateurs du service $s" }
foreach ($s in @(@('NTE','Siege de Nantes'),@('ST2','Site distant 2'),@('ST3','Site distant 3'),@('Legacy','Postes Windows 8 isoles (VLAN 99) en attente de migration'))) {
  New-OU $s[0] "OU=Ordinateurs,$base" $s[1]
}
New-OU 'Globaux'    "OU=Groupes,$base" 'GG_ : un groupe global par service (les comptes)'
New-OU 'Ressources' "OU=Groupes,$base" 'DL_ : un groupe domaine local par partage et par droit (les permissions)'

# --- 2. Groupes globaux : un par service (A -> G) ---
foreach ($s in $services.Keys) { New-Grp "GG_$($services[$s])" Global "OU=Globaux,OU=Groupes,$base" "Tous les collaborateurs du service $s" }
New-Grp 'GG_ADMINS_SI' Global "OU=Globaux,OU=Groupes,$base" 'Administrateurs du SI (comptes adm-)'

# --- 3. Groupes domaine local : un par partage et par droit (DL -> P) ---
$partages = 'COMMUN','DIRECTION','RH','COMPTABILITE','COMMERCIAL','SUPPORT'
foreach ($p in $partages) {
  New-Grp "DL_${p}_RW" DomainLocal "OU=Ressources,OU=Groupes,$base" "Lecture et ecriture (Modification NTFS) sur le partage $p"
  New-Grp "DL_${p}_R"  DomainLocal "OU=Ressources,OU=Groupes,$base" "Lecture seule sur le partage $p"
}

# --- 4. Imbrication G -> DL selon la matrice des droits du livrable 1 (tableau 1) ---
#     RW = lecture et ecriture ; R = lecture seule ; absent = aucun acces
$matrice = @{
  'GG_DIRECTION'    = @{ COMMUN='RW'; DIRECTION='RW'; RH='RW'; COMPTABILITE='RW'; COMMERCIAL='RW'; SUPPORT='RW' }
  'GG_RH'           = @{ COMMUN='RW'; RH='RW'; COMPTABILITE='R' }
  'GG_COMPTABILITE' = @{ COMMUN='RW'; RH='R'; COMPTABILITE='RW'; COMMERCIAL='R' }
  'GG_COMMERCIAL'   = @{ COMMUN='RW'; COMMERCIAL='RW'; SUPPORT='R' }
  'GG_SUPPORT'      = @{ COMMUN='RW'; COMMERCIAL='R'; SUPPORT='RW' }
}
foreach ($gg in $matrice.Keys) {
  foreach ($p in $matrice[$gg].Keys) {
    $dl = "DL_${p}_$($matrice[$gg][$p])"
    Add-ADGroupMember -Identity $dl -Members $gg -ErrorAction SilentlyContinue
  }
}
Write-Host "Matrice des droits appliquee aux groupes DL_" -ForegroundColor Green

# --- 5. Delegation aux RH : creer, modifier, desactiver et reinitialiser les comptes de l'OU Utilisateurs ---
$ouUsers = "OU=Utilisateurs,$base"
$rh = 'GREENRESO\GG_RH'
dsacls $ouUsers /I:T /G "${rh}:CCDC;user" | Out-Null                      # creer et supprimer des comptes utilisateur
dsacls $ouUsers /I:S /G "${rh}:GA;;user" | Out-Null                       # gerer toutes les proprietes des comptes
dsacls $ouUsers /I:S /G "${rh}:CA;Reset Password;user" | Out-Null         # reinitialiser les mots de passe
dsacls "OU=Desactives,$base" /I:T /G "${rh}:CCDC;user" | Out-Null          # deplacer les comptes des partants
Write-Host "Delegation de l'OU Utilisateurs accordee au groupe GG_RH" -ForegroundColor Green

# --- 6. Les nouveaux ordinateurs joints au domaine arrivent dans l'OU NTE ---
redircmp "OU=NTE,OU=Ordinateurs,$base" | Out-Null

Get-ADOrganizationalUnit -Filter * -SearchBase $base | Sort-Object DistinguishedName | Format-Table Name, DistinguishedName -AutoSize
