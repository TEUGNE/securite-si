<#
  GreenReso - Livrable 3 - Script 06 : depart d'un collaborateur (utilisable par les RH)
  Desactive le compte, retire tous ses groupes (donc tous ses acces), le deplace dans l'OU Desactives
  et note la date de depart. Le compte et son dossier PERSO sont conserves 90 jours pour la sauvegarde.
  Exemple : .\06_Desactiver-Collaborateur.ps1 -Identifiant lucas.martin
#>
param([Parameter(Mandatory)][string]$Identifiant)
Import-Module ActiveDirectory
$u = Get-ADUser $Identifiant -Properties MemberOf
$base = "OU=GreenReso,$((Get-ADDomain).DistinguishedName)"
foreach ($g in $u.MemberOf) { Remove-ADGroupMember -Identity $g -Members $u -Confirm:$false }
Disable-ADAccount $u
Set-ADUser $u -Description "Parti le $(Get-Date -Format dd/MM/yyyy) - suppression prevue le $((Get-Date).AddDays(90).ToString('dd/MM/yyyy'))"
Move-ADObject $u.DistinguishedName -TargetPath "OU=Desactives,$base"
Write-Host "Compte $Identifiant desactive, retire de ses groupes et deplace dans l'OU Desactives." -ForegroundColor Yellow
