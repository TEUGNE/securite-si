<#
  GreenReso - Livrable 3 - Script 03
  Cree automatiquement l'arborescence des dossiers de SRV-FIC01 (ici SRV-AD01 dans la maquette),
  applique les droits NTFS a partir des groupes DL_, cree les partages SMB et les quotas.

  Arborescence :
    D:\Partages (ou C:\Partages)
     +- COMMUN        documents communs a toute l'entreprise
     +- DIRECTION     +- RH     +- COMPTABILITE     +- COMMERCIAL     +- SUPPORT
     +- PERSO         un sous-dossier par collaborateur (cree par le script RH)
#>
param([string]$Racine = 'C:\Partages')
Import-Module ActiveDirectory, SmbShare
$nb = (Get-ADDomain).NetBIOSName      # GREENRESO
# Noms des comptes integres resolus par SID : le script fonctionne sur un Windows francais ou anglais
function Nom-Sid($sid) { (New-Object Security.Principal.SecurityIdentifier $sid).Translate([Security.Principal.NTAccount]).Value }
$admins  = Nom-Sid 'S-1-5-32-544'                                   # BUILTIN\Administrateurs
$system  = Nom-Sid 'S-1-5-18'                                       # NT AUTHORITY\SYSTEM
$duUsers = Nom-Sid "$((Get-ADDomain).DomainSID.Value)-513"          # GREENRESO\Utilisateurs du domaine

# Sous-dossiers de travail proposes pour chaque service (modifiables)
$structure = [ordered]@{
  COMMUN       = @('Annonces', 'Modeles', 'Procedures', 'Sobriete-numerique')
  DIRECTION    = @('Comites', 'Strategie', 'Contrats-cadres')
  RH           = @('Recrutement', 'Formation', 'Dossiers-personnel', 'Paie')
  COMPTABILITE = @('Factures-clients', 'Factures-fournisseurs', 'Budgets', 'Bilans')
  COMMERCIAL   = @('Clients', 'Propositions', 'Contrats', 'Salons')
  SUPPORT      = @('Tickets', 'Documentation-GreenPilot', 'Procedures-intervention')
}

function Set-AclGroupe($chemin, [string[]]$rw, [string[]]$r) {
  $acl = New-Object System.Security.AccessControl.DirectorySecurity
  $acl.SetAccessRuleProtection($true, $false)                       # coupe l'heritage du dossier parent
  $herit = 'ContainerInherit,ObjectInherit'
  $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($admins,'FullControl',$herit,'None','Allow')))
  $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($system,'FullControl',$herit,'None','Allow')))
  foreach ($g in $rw) { $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule("$nb\$g",'Modify',$herit,'None','Allow'))) }
  foreach ($g in $r)  { $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule("$nb\$g",'ReadAndExecute',$herit,'None','Allow'))) }
  Set-Acl -Path $chemin -AclObject $acl
}

New-Item $Racine -ItemType Directory -Force | Out-Null

foreach ($p in $structure.Keys) {
  $d = Join-Path $Racine $p
  New-Item $d -ItemType Directory -Force | Out-Null
  foreach ($s in $structure[$p]) { New-Item (Join-Path $d $s) -ItemType Directory -Force | Out-Null }
  # NTFS : modification pour DL_<PARTAGE>_RW, lecture pour DL_<PARTAGE>_R (Administrateurs et SYSTEM en controle total)
  Set-AclGroupe $d @("DL_${p}_RW") @("DL_${p}_R")
  # Partage SMB : les droits fins sont portes par NTFS ; l'enumeration basee sur l'acces masque les dossiers interdits
  if (-not (Get-SmbShare -Name $p -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name $p -Path $d -ChangeAccess $duUsers -FullAccess $admins `
      -FolderEnumerationMode AccessBased -Description "Partage $p GreenReso" | Out-Null
  }
  Write-Host "Partage \\$env:COMPUTERNAME\$p cree avec ses droits NTFS" -ForegroundColor Green
}

# Cas particulier RH\Paie : heritage coupe, reserve a la Direction et aux RH en lecture/ecriture, pas a la Comptabilite
Set-AclGroupe (Join-Path $Racine 'RH\Paie') @('DL_RH_RW') @()

# PERSO : chaque collaborateur ne voit et ne modifie que son dossier (cree par 04_Importer-Collaborateurs-RH.ps1)
$perso = Join-Path $Racine 'PERSO'
New-Item $perso -ItemType Directory -Force | Out-Null
$acl = New-Object System.Security.AccessControl.DirectorySecurity
$acl.SetAccessRuleProtection($true, $false)
$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($admins,'FullControl','ContainerInherit,ObjectInherit','None','Allow')))
$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($system,'FullControl','ContainerInherit,ObjectInherit','None','Allow')))
$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($duUsers,'ReadAndExecute','None','None','Allow')))  # traverser la racine seulement
Set-Acl $perso $acl
if (-not (Get-SmbShare -Name 'PERSO$' -ErrorAction SilentlyContinue)) {
  New-SmbShare -Name 'PERSO$' -Path $perso -ChangeAccess $duUsers -FullAccess $admins `
    -FolderEnumerationMode AccessBased -Description 'Dossiers personnels (partage cache)' | Out-Null
}
Write-Host "Partage cache \\$env:COMPUTERNAME\PERSO$ cree" -ForegroundColor Green

# Quotas FSRM (sobriete numerique) : 2 Go par dossier personnel, 20 Go d'alerte par partage de service
if (Get-Command New-FsrmQuotaTemplate -ErrorAction SilentlyContinue) {
  if (-not (Get-FsrmQuotaTemplate -Name 'GR-PERSO-2Go' -ErrorAction SilentlyContinue)) { New-FsrmQuotaTemplate -Name 'GR-PERSO-2Go' -Size 2GB | Out-Null }
  if (-not (Get-FsrmAutoQuota -Path $perso -ErrorAction SilentlyContinue)) { New-FsrmAutoQuota -Path $perso -Template 'GR-PERSO-2Go' | Out-Null }
  foreach ($p in $structure.Keys) {
    $d = Join-Path $Racine $p
    if (-not (Get-FsrmQuota -Path $d -ErrorAction SilentlyContinue)) { New-FsrmQuota -Path $d -Size 20GB -SoftLimit | Out-Null }
  }
  Write-Host "Quotas FSRM appliques" -ForegroundColor Green
}

Get-SmbShare | Where-Object { $_.Path -like "$Racine*" } | Format-Table Name, Path, FolderEnumerationMode -AutoSize
