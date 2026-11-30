<#
  GreenReso - Livrable 3 - Script 07
  Les RH n'ont pas de droit d'ecriture sur le serveur de fichiers (moindre privilege).
  Ce script, execute par le compte SYSTEM toutes les 15 minutes sur le serveur, cree le dossier PERSO
  de chaque nouveau collaborateur (droits : lui seul + administrateurs).
  Lancer une fois avec -Installer pour creer la tache planifiee.
#>
param([switch]$Installer, [string]$Racine = 'C:\Partages')
if ($Installer) {
  $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Racine `"$Racine`""
  $t = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15)
  Register-ScheduledTask -TaskName 'GreenReso - Dossiers PERSO' -Action $a -Trigger $t -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
  Write-Host "Tache planifiee 'GreenReso - Dossiers PERSO' installee (toutes les 15 min)." -ForegroundColor Green
}
Import-Module ActiveDirectory
$nb = (Get-ADDomain).NetBIOSName
$base = "OU=Utilisateurs,OU=GreenReso,$((Get-ADDomain).DistinguishedName)"
foreach ($u in Get-ADUser -Filter 'Enabled -eq $true' -SearchBase $base) {
  $d = Join-Path (Join-Path $Racine 'PERSO') $u.SamAccountName
  if (-not (Test-Path $d)) {
    New-Item $d -ItemType Directory -Force | Out-Null
    $acl = Get-Acl $d
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule("$nb\$($u.SamAccountName)",'Modify','ContainerInherit,ObjectInherit','None','Allow')))
    Set-Acl $d $acl
    Write-Host "Dossier PERSO cree : $($u.SamAccountName)"
  }
}
