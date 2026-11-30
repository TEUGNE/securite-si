# Systèmes d'information et sécurité

Projets réalisés au CESI École d'ingénieurs (3e année, bloc Systèmes d'information et sécurité, novembre 2026).

| Projet | Sujet | Outils |
|---|---|---|
| [GreenReso](GreenReso/) | Concevoir, déployer et sécuriser le SI d'une PME de 40 salariés sur 3 sites | Windows Server, Active Directory, DNS, DHCP, GPO, NTFS, PowerShell, draw.io |
| [TechNova](TechNova/) | Construire puis sécuriser le SI d'une start-up, jusqu'à la réponse à une intrusion | Active Directory, GPO, PowerShell, pare-feu, MITRE ATT&CK |

---

## GreenReso : le SI d'une PME sur 3 sites

GreenReso est une entreprise nantaise de 40 salariés (5 services, 3 sites) dont le SI s'est construit
sans plan : réseau plat, aucun annuaire, comptes créés à la main, sauvegardes sur disques externes.

### Livrable 1 : schéma d'infrastructure cible
[Dossier](GreenReso/livrable1_schema_infrastructure/) · [Rapport PDF](GreenReso/livrable1_schema_infrastructure/GreenReso_Livrable1.pdf) · [Schéma](GreenReso/livrable1_schema_infrastructure/GreenReso_L1_schema_infrastructure.png)

- Analyse de l'existant et des risques.
- Architecture cible : un VLAN par service, plan d'adressage et de nommage, serveurs virtualisés (AD, DNS, DHCP, fichiers).
- Sécurité : pare-feu sur chaque site, VPN IPsec entre les sites, Wi-Fi 802.1X et Wi-Fi invités isolé, sauvegardes 3-2-1.

![Schéma d'infrastructure GreenReso](GreenReso/livrable1_schema_infrastructure/GreenReso_L1_schema_infrastructure.png)

### Livrable 2 : sensibilisation à la cybersécurité
[Support PDF](GreenReso/livrable2_sensibilisation_cybersecurite/GreenReso_L2_sensibilisation_cybersecurite.pdf)

Support de sensibilisation des salariés aux bonnes pratiques de sécurité.

### Livrable 3 : maquette technique et scripts PowerShell
[Rapport avec captures](GreenReso/livrable3_maquette_technique/GreenReso_Livrable3_avec_captures.pdf) · [Guide de démonstration](GreenReso/livrable3_maquette_technique/GreenReso_Livrable3_GUIDE_DEMO.pdf) · [Scripts](GreenReso/livrable3_maquette_technique/scripts/) · [Captures](GreenReso/livrable3_maquette_technique/captures/)

Déploiement sur maquette d'un contrôleur de domaine `greenreso.local`, entièrement automatisé en PowerShell :

| Script | Rôle |
|---|---|
| `00_Creer-Domaine.ps1` | Installe AD DS et crée le domaine |
| `01_Configurer-DNS-DHCP.ps1` | Configure l'étendue DHCP selon le plan d'adressage et la zone DNS inverse |
| `02_Creer-Structure-AD.ps1` | Crée les OU, les groupes par service et la délégation aux RH |
| `03_Creer-Arborescence-Partages.ps1` | Crée les partages par service, les droits NTFS et les quotas |
| `04_Importer-Collaborateurs-RH.ps1` | Crée les comptes à partir d'un CSV rempli par les RH (sans droits d'administrateur) |
| `05_Creer-GPO.ps1` | Politique de mots de passe, mot de passe renforcé pour les admins, GPO de sécurité |
| `06_Desactiver-Collaborateur.ps1` | Départ d'un collaborateur : désactive le compte, retire ses accès, le conserve 90 jours |
| `07_Tache-Dossiers-PERSO.ps1` | Tâche planifiée qui crée le dossier personnel des nouveaux arrivants (moindre privilège pour les RH) |
| `connexion.bat` | Monte les lecteurs réseau selon le service de l'utilisateur |

Les captures montrent le résultat sur la maquette : AD, DHCP, DNS, partages, droits NTFS, quotas, GPO,
puis côté poste client (lecteurs montés, Panneau de configuration et invite de commandes bloqués, accès refusé).

> Les scripts sont faits pour une maquette de test. Les noms du fichier `nouveaux_collaborateurs.csv` sont fictifs.

---

## TechNova : construire puis sécuriser le SI d'une start-up

Étude de cas en trois prosits sur la start-up fictive TechNova.

| Prosit | Sujet | Fichier |
|---|---|---|
| 1 | Architecture SI cible : Active Directory, DNS, DMZ, virtualisation, matrice des flux du pare-feu | [Prosit 1](TechNova/Prosit1_Architecture_SI_TechNova.docx) · [Schéma](TechNova/Schema_architecture_TechNova.png) |
| 2 | Sécurisation des accès : AD par service et par niveau (AGDLP, ANSSI), droits NTFS, GPO, mots de passe et authentification forte | [Prosit 2](TechNova/Prosit2_Securisation_des_acces_TechNova.pdf) |
| 3 | Réponse à une intrusion : analyse MITRE ATT&CK, scripts PowerShell défensifs, pare-feu, SIEM simple, guide de bonnes pratiques | [Prosit 3](TechNova/Prosit3_Reponse_a_intrusion_TechNova.pdf) |

![Schéma d'architecture TechNova](TechNova/Schema_architecture_TechNova.png)

---

Ryan Jores Teugne Signe · élève ingénieur au CESI · [github.com/TEUGNE](https://github.com/TEUGNE)
