<#
  GreenReso - Livrable 3 - Script 04 : SCRIPT RH
  Cree automatiquement les comptes des nouveaux collaborateurs a partir d'un fichier CSV rempli par les RH.
  Utilisable par un membre du groupe GG_RH (delegation sur l'OU Utilisateurs) : aucun droit d'administrateur requis.

  Format du CSV (separateur ;) :  Prenom;Nom;Service;Site;Fonction
     Service : Direction | RH | Comptabilite | Commercial | Support
     Site    : NTE | ST2 | ST3

  Pour chaque ligne, le script :
    1. construit l'identifiant selon le plan de nommage : prenom.nom (sans accent, minuscules, 20 caracteres max ;
       un chiffre est ajoute en cas d'homonyme : prenom.nom2) ;
    2. cree le compte dans l'OU de son service, avec un mot de passe provisoire a changer a la premiere connexion ;
    3. l'ajoute au groupe global de son service (GG_<SERVICE>) : les droits sur les partages en decoulent ;
    4. cree son dossier personnel \\SRV\PERSO$\<identifiant> accessible a lui seul (lecteur H:) ;
    5. lui affecte le script de connexion qui monte ses lecteurs reseau ;
    6. ecrit un compte rendu CSV (identifiants et mots de passe provisoires a remettre en main propre).

  Exemple :  .\04_Importer-Collaborateurs-RH.ps1 -Fichier .\nouveaux_collaborateurs.csv
#>
param(
  [Parameter(Mandatory)][string]$Fichier,
  [string]$Serveur  = $env:COMPUTERNAME,
  [string]$Racine   = 'C:\Partages',
  [string]$Rapport  = ".\comptes_crees_$(Get-Date -Format yyyyMMdd_HHmm).csv"
)
Import-Module ActiveDirectory
$dom    = Get-ADDomain
$base   = "OU=GreenReso,$($dom.DistinguishedName)"
$upnSuf = $dom.DNSRoot
$services = @{ direction='Direction'; rh='RH'; comptabilite='Comptabilite'; commercial='Commercial'; support='Support' }
$sites    = @{ nte='Nantes (siege)'; st2='Site 2'; st3='Site 3' }

function Sans-Accent([string]$s) {
  $n = $s.Normalize([Text.NormalizationForm]::FormD)
  (-join ($n.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })) -replace "[^A-Za-z0-9\-]", ''
}
function Nouveau-MotDePasse {
  $maj='ABCDEFGHJKLMNPQRSTUVWXYZ'; $min='abcdefghijkmnopqrstuvwxyz'; $chi='23456789'; $spe='!#$%*+-?'
  $p = (1..4|%{$maj[(Get-Random -Max $maj.Length)]}) + (1..5|%{$min[(Get-Random -Max $min.Length)]}) + (1..3|%{$chi[(Get-Random -Max $chi.Length)]}) + (1..2|%{$spe[(Get-Random -Max $spe.Length)]})
  -join ($p | Sort-Object { Get-Random })      # 14 caracteres, conforme a la politique du domaine (12 minimum)
}

$lignes = Import-Csv -Path $Fichier -Delimiter ';' -Encoding UTF8
$resultat = @()
foreach ($l in $lignes) {
  $svc = $services[($l.Service.Trim().ToLower())]
  $site = $l.Site.Trim().ToUpper()
  if (-not $svc)  { Write-Warning "Ligne ignoree ($($l.Prenom) $($l.Nom)) : service inconnu '$($l.Service)'"; continue }
  if (-not $sites[$site.ToLower()]) { Write-Warning "Ligne ignoree ($($l.Prenom) $($l.Nom)) : site inconnu '$($l.Site)'"; continue }

  # 1. Identifiant prenom.nom unique
  $racineId = ((Sans-Accent $l.Prenom) + '.' + (Sans-Accent $l.Nom)).ToLower()
  if ($racineId.Length -gt 19) { $racineId = $racineId.Substring(0,19) }
  $sam = $racineId; $i = 2
  while (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) { $sam = "$racineId$i"; $i++ }

  # 2. Creation du compte dans l'OU du service
  $mdp  = Nouveau-MotDePasse
  $ou   = "OU=$svc,OU=Utilisateurs,$base"
  $dossierPerso = "\\$Serveur\PERSO$\$sam"
  # Nom affiche unique dans l'OU : en cas d'homonyme, l'identifiant est ajoute entre parentheses
  $nomAffiche = "$($l.Prenom) $($l.Nom.ToUpper())"
  if (Get-ADUser -Filter "Name -eq '$nomAffiche'" -SearchBase $ou -ErrorAction SilentlyContinue) { $nomAffiche = "$nomAffiche ($sam)" }
  try {
  New-ADUser -ErrorAction Stop -Name $nomAffiche -GivenName $l.Prenom -Surname $l.Nom.ToUpper() `
    -SamAccountName $sam -UserPrincipalName "$sam@$upnSuf" -DisplayName "$($l.Prenom) $($l.Nom.ToUpper())" `
    -Department $svc -Title $l.Fonction -Office $sites[$site.ToLower()] -Company 'GreenReso' `
    -Path $ou -AccountPassword (ConvertTo-SecureString $mdp -AsPlainText -Force) `
    -ChangePasswordAtLogon $true -Enabled $true -HomeDrive 'H:' -HomeDirectory $dossierPerso -ScriptPath 'connexion.bat'
  } catch { Write-Warning "Compte non cree pour $($l.Prenom) $($l.Nom) : $($_.Exception.Message)"; continue }

  # 3. Groupe global du service
  Add-ADGroupMember -Identity "GG_$($svc.ToUpper())" -Members $sam

  # 4. Dossier personnel : controle total pour l'utilisateur seul (et les administrateurs pour la sauvegarde)
  $d = Join-Path (Join-Path $Racine 'PERSO') $sam
  #    Si le script est lance par les RH (sans droit sur le serveur), la tache planifiee 07 cree le dossier.
  try {
    New-Item $d -ItemType Directory -Force -ErrorAction Stop | Out-Null
    $acl = Get-Acl $d
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule("$($dom.NetBIOSName)\$sam",'Modify','ContainerInherit,ObjectInherit','None','Allow')))
    Set-Acl $d $acl
  } catch { Write-Host "  Dossier PERSO de $sam : sera cree par la tache planifiee du serveur" -ForegroundColor DarkYellow }

  Write-Host ("Cree : {0,-22} {1,-13} {2}" -f $sam, $svc, $sites[$site.ToLower()]) -ForegroundColor Green
  $resultat += [pscustomobject]@{ Identifiant=$sam; Nom="$($l.Prenom) $($l.Nom.ToUpper())"; Service=$svc; Site=$site; MotDePasseProvisoire=$mdp }
}

$resultat | Export-Csv -Path $Rapport -Delimiter ';' -NoTypeInformation -Encoding UTF8
Write-Host "`n$($resultat.Count) compte(s) cree(s). Compte rendu : $Rapport" -ForegroundColor Cyan
Write-Host "Remettre chaque mot de passe provisoire en main propre, puis supprimer le compte rendu." -ForegroundColor Yellow
