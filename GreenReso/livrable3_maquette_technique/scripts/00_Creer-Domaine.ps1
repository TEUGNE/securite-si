<#
  GreenReso - Livrable 3 - Script 00
  Promotion de SRV-AD01 en controleur de la nouvelle foret greenreso.local (AD DS + DNS).
  A lancer une seule fois, en administrateur, sur SRV-AD01 (10.1.10.10). Le serveur redemarre a la fin.
#>
param([Parameter(Mandatory)][string]$MotDePasseDSRM)

Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools | Out-Null
Import-Module ADDSDeployment
Install-ADDSForest `
  -DomainName 'greenreso.local' -DomainNetbiosName 'GREENRESO' `
  -ForestMode 'WinThreshold' -DomainMode 'WinThreshold' `
  -InstallDns -SafeModeAdministratorPassword (ConvertTo-SecureString $MotDePasseDSRM -AsPlainText -Force) `
  -NoRebootOnCompletion:$false -Force
