# TP d'évaluation : Cloud Computing et Méthodes DevOps (BUT3 RT)

## Architecture

```
                       ┌───────────────────────────────────────────┐
                       │           iwan (réseau externe)           │
                       └─────────────────────┬─────────────────────┘
                                             │
┌────────────────────────────────────────────┴─────────────────────────────────────────────┐
│ Routeur vers iwan                                                                        │
│ Subnet 192.168.30.0/24                                                                   │
│                                                                                          │
│ ┌────────────────────┐┌────────────────────┐┌────────────────────┐┌────────────────────┐ │
│ │ vm-recette         ││ vm-preprod         ││ vm-prod            ││ vm-backup          │ │
│ │ 192.168.30.10      ││ 192.168.30.11      ││ 192.168.30.12      ││ 192.168.30.13      │ │
│ │ m1.nano            ││ m1.micro           ││ m1.micro           ││ m1.nano            │ │
│ │ IP flottante       ││ IP flottante       ││ IP flottante       ││ Pas d'IP flottante │ │
│ │ Pkg: nginx,        ││ Pkg: nginx,        ││ Pkg: nginx,        ││ Pkg: rsync         │ │
│ │      postgresql    ││      postgresql    ││      postgresql    ││                    │ │
│ └────────────────────┘└────────────────────┘└────────────────────┘└────────────────────┘ │
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

## Instructions
En binôme, avec __Bash__, __OpenStack CLI__ et __cloud-init__, écrivez un script de déploiement d'infrastructure sur l'OpenStack de l'IUT.
- Paramètre du script : `<nomDuClient>`. Le script déploie toute l'infrastructure du client : les trois environnements (recette, preprod, prod) et la VM de sauvegarde.
- Pas d'interaction avec l'utilisateur, __les variables sont déclarées dans un fichier séparé__.
- Mettez à disposition un script pour supprimer les ressources, avec le même paramètre.

__Infrastructure :__ (voir le schéma)
- Image `debian-13-generic-cloud-v2026.02`, flavors : voir le schéma.
- Réseau externe `iwan` (ID `6f25282c-0ad5-4f3d-bba0-563d09c7f6b8`).
- DNS `10.26.255.253`.
- Nommage : `<étudiant1>.<étudiant2>.<client>.<rôle>`, pour toutes les ressources (ex. `dupont.dupond.acme.vm-prod`).
- Règles réseau selon le principe du moindre privilège :
  - vm-recette et vm-preprod : SSH, HTTP, HTTPS, PostgreSQL et ICMP depuis l'extérieur ;
  - vm-prod : SSH, HTTP, HTTPS et ICMP depuis l'extérieur ;
  - vm-backup : SSH et ICMP depuis les trois autres VMs.

__Configuration système (cloud-init) :__
- Mise à jour du système au premier démarrage.
- Nom d'hôte de chaque VM : son rôle sans le préfixe `vm-` (`recette`, `preprod`, `prod`, `backup`).
- Paquets communs : `vim`, `git`, `curl`, `htop`, `python3`.
- Paquets par rôle : voir le schéma.
- SSH :
  - les clés publiques sont renseignées dans le fichier de variables, sans génération automatique par les scripts ;
  - l'accès à vm-backup se fait par rebond via l'une des trois autres VMs.
- Trois utilisateurs : `ansible`, `admin` et `dev`. Sudo ne demande pas de mot de passe.
- `ansible` et `admin` ont accès à toutes les machines, avec sudo. Les droits de `dev` sont les suivants :

| `dev` | vm-recette | vm-preprod | vm-prod | vm-backup |
|---|---|---|---|---|
| Droits | sudo | sans sudo | sans sudo | aucun accès |

__Livrable :__
- Dépôt __privé__ sur __gitlab.com__, dont le nom contient le __nom des deux étudiants__. Ajoutez le formateur en tant que « développeur ».
- Un pipeline GitLab CI vérifie les scripts avec Shellcheck à chaque push (runners partagés de gitlab.com).
- Si une IA générative a été utilisée : un paragraphe dédié dans le readme (outil, méthode de travail).
- Dernier push au plus tard le __20 décembre 2026__.

## Documentation
- [OpenStack CLI](https://docs.openstack.org/python-openstackclient/latest/cli/command-list.html)
- [cloud-init](https://cloudinit.readthedocs.io/en/latest/)
- [GitLab CI/CD](https://docs.gitlab.com/ci/)
- [Shellcheck](https://www.shellcheck.net/)

## Remarques
- Le client OpenStack s'installe de préférence depuis les paquets de la distribution (apt).
- Authentification par identifiant d'application : dans l'interface web Openstack, __Identité > Identifiants d'application__, rôle `member`, générez le secret sans caractères spéciaux, puis téléchargez le fichier `openrc`.

## Critères d'évaluation

__Qualité du readme.md :__
- Objectif du dépôt
- Prérequis
- Utilisation des scripts
- ...

__Historique Git :__
- Nombre et contenu des commits
- Messages de commits
- Répartition du travail

__Qualité du code :__
- Compatibilité Shellcheck, pipeline GitLab CI fonctionnel
- Modularité et réutilisabilité
- Gestion des erreurs
- Utilisation de fichiers différents pour déclarer les variables, les fonctions
- Nommage des fichiers, variables et fonctions
- Commentaires, indentation...

__État des ressources déployées :__
- Conformité à l'énoncé : nommage, configuration et règles réseau, configuration système (cloud-init, utilisateurs, SSH)
- Déploiement complet à partir du seul nom du client
- Suppression complète des ressources

__Échange oral avec le formateur :__
- Méthode de travail
- Répartition des tâches
- Maîtrise et compréhension du code
