<#
  GreenReso - Livrable 3 - Script 01
  Configure le DHCP de SRV-AD01 (etendue de la maquette) et la zone DNS inverse.
  Plan d'adressage du livrable 1 : .1 passerelle, .2 a .99 adresses fixes, .100 a .250 DHCP, .251 a .254 reserve.
#>
Import-Module DhcpServer, DnsServer

# Zone de recherche inverse 10.1.10.0/24 (resolution IP -> nom pour le depannage et les journaux)
if (-not (Get-DnsServerZone -Name '10.1.10.in-addr.arpa' -ErrorAction SilentlyContinue)) {
  Add-DnsServerPrimaryZone -NetworkId '10.1.10.0/24' -ReplicationScope Forest
}

# Autorisation du serveur DHCP dans l'Active Directory
if (-not (Get-DhcpServerInDC | Where-Object IPAddress -eq '10.1.10.10')) {
  Add-DhcpServerInDC -DnsName 'SRV-AD01.greenreso.local' -IPAddress 10.1.10.10
}
Add-DhcpServerSecurityGroup -ErrorAction SilentlyContinue

# Etendue de la maquette (equivalent du VLAN de postes) : 10.1.10.100 a 10.1.10.250
if (-not (Get-DhcpServerv4Scope -ScopeId 10.1.10.0 -ErrorAction SilentlyContinue)) {
  Add-DhcpServerv4Scope -Name 'MAQUETTE-NTE' -StartRange 10.1.10.100 -EndRange 10.1.10.250 `
    -SubnetMask 255.255.255.0 -LeaseDuration (New-TimeSpan -Days 8) -State Active
}
Set-DhcpServerv4OptionValue -ScopeId 10.1.10.0 -Router 10.1.10.1 -DnsServer 10.1.10.10 -DnsDomain 'greenreso.local' -Force

# Indique au Gestionnaire de serveur que la configuration post-installation DHCP est faite
Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name ConfigurationState -Value 2
Restart-Service DHCPServer
Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, State -AutoSize
