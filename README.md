# SAE 5.02 – TP d'évaluation Cloud Computing & DevOps (BUT3 RT)

Espace de travail commun du binôme pour le TP d'évaluation Cloud/DevOps. **Chacun réalise toute l'infrastructure de son côté**, en suivant la même procédure.

- **Sujet complet (copie fidèle de l'énoncé)** : [docs/SUJET.md](docs/SUJET.md)
- **Dépôt du rendu (code)** : <https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops> (privé)
- **Source officielle** : <https://gitlab.com/jlegrand.courses/tp_butrt3_eval>
- **👉 Procédure détaillée étape par étape** : [docs/PROCEDURE.md](docs/PROCEDURE.md)
- **👉 Procédure pour Tancrède (branche `langard`)** : [docs/PROCEDURE-LANGARD.md](docs/PROCEDURE-LANGARD.md)
- **👉 Reprise depuis l'état actuel (17/12)** : [docs/REPRISE.md](docs/REPRISE.md)
- **Suivi des tâches** : [docs/TACHES.md](docs/TACHES.md) et les [issues GitHub](../../issues)
- **Règles de travail à deux** : [CONTRIBUTING.md](CONTRIBUTING.md)

> ⏰ **Date limite : dernier push au plus tard le 20 décembre 2026**, sur le dépôt **privé gitlab.com** (voir « Livrable »).

---

## 1. Ce qu'on doit faire, en résumé

Écrire en **Bash + OpenStack CLI + cloud-init** un script qui déploie, sur l'OpenStack de l'IUT, toute l'infrastructure d'un client à partir de **son seul nom**, plus un script qui **supprime** tout avec le même paramètre.

```
./deploy.sh  <nomDuClient>   # crée réseau, routeur, groupes de sécurité, 4 VMs, IP flottantes
./destroy.sh <nomDuClient>   # supprime toutes les ressources de ce client
```

- Aucune interaction avec l'utilisateur.
- **Toutes les variables dans un fichier séparé** (et les fonctions dans un autre fichier).

## 2. Architecture à déployer

| VM | IP fixe | Flavor | IP flottante | Paquets spécifiques | Hostname |
|---|---|---|---|---|---|
| vm-recette | 192.168.30.10 | m1.nano | oui | nginx, postgresql | `recette` |
| vm-preprod | 192.168.30.11 | m1.micro | oui | nginx, postgresql | `preprod` |
| vm-prod | 192.168.30.12 | m1.micro | oui | nginx, postgresql | `prod` |
| vm-backup | 192.168.30.13 | m1.nano | **non** | rsync | `backup` |

- Sous-réseau **192.168.30.0/24**, routeur vers le réseau externe **`iwan`** (ID `6f25282c-0ad5-4f3d-bba0-563d09c7f6b8`).
- DNS : **10.26.255.253**.
- Image : **`debian-13-generic-cloud-v2026.02`**.
- Nommage de **toutes** les ressources : `<étudiant1>.<étudiant2>.<client>.<rôle>` (ex. `dupont.dupond.acme.vm-prod`).

### Règles réseau (moindre privilège)

| VM | Autorisé | Depuis |
|---|---|---|
| vm-recette | SSH, HTTP, HTTPS, PostgreSQL, ICMP | extérieur |
| vm-preprod | SSH, HTTP, HTTPS, PostgreSQL, ICMP | extérieur |
| vm-prod | SSH, HTTP, HTTPS, ICMP (**pas** PostgreSQL) | extérieur |
| vm-backup | SSH, ICMP | **uniquement** les 3 autres VMs |

## 3. Configuration système (cloud-init)

- Mise à jour du système au premier démarrage.
- Hostname = rôle sans `vm-` (`recette`, `preprod`, `prod`, `backup`).
- Paquets communs : `vim`, `git`, `curl`, `htop`, `python3` + paquets par rôle (tableau ci-dessus).
- SSH :
  - clés publiques **renseignées dans le fichier de variables** (aucune génération automatique par les scripts) ;
  - accès à vm-backup **par rebond** (ProxyJump) via l'une des 3 autres VMs.
- Utilisateurs `ansible`, `admin`, `dev` ; sudo **sans mot de passe**.

| Utilisateur | vm-recette | vm-preprod | vm-prod | vm-backup |
|---|---|---|---|---|
| `ansible` | sudo | sudo | sudo | sudo |
| `admin` | sudo | sudo | sudo | sudo |
| `dev` | sudo | sans sudo | sans sudo | **aucun accès** |

## 4. Livrable

- Dépôt **privé sur gitlab.com**, dont le nom contient **le nom des deux étudiants**. Ajouter le formateur en **« développeur »**.
- **Pipeline GitLab CI** qui passe **Shellcheck** sur les scripts à chaque push (runners partagés gitlab.com).
- Si une IA générative est utilisée : **paragraphe dédié dans le readme** (outil, méthode de travail).
- Dernier push : **20 décembre 2026** au plus tard.

> ℹ️ Ce dépôt GitHub ne contient que nos notes (sujet, procédure, suivi). **Tout le code se commite sur le dépôt GitLab privé [monteil-langard_tp-devops](https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops)**, accessible à nous deux et au formateur.

## 5. Critères d'évaluation (à garder en tête)

- **readme.md** : objectif, prérequis, utilisation des scripts…
- **Historique Git** : nombre/contenu des commits, messages, **répartition du travail entre nous deux**.
- **Code** : Shellcheck OK + CI fonctionnelle, modularité, gestion des erreurs, fichiers séparés variables/fonctions, nommage, commentaires, indentation.
- **Ressources déployées** : conformité (nommage, réseau, cloud-init, utilisateurs, SSH), déploiement complet depuis le seul nom du client, suppression complète.
- **Oral** : méthode de travail, répartition des tâches, maîtrise du code (chacun doit comprendre **tout** le code).

## 6. Prérequis / mise en route

1. Installer le client OpenStack depuis les paquets : `sudo apt install python3-openstackclient`.
2. Dans l'interface OpenStack : **Identité > Identifiants d'application** → rôle `member`, secret **sans caractères spéciaux** → télécharger le fichier `openrc` (⚠️ ne **jamais** le committer).
3. `source <fichier-openrc>.sh` puis `openstack server list` pour vérifier.
4. Installer `shellcheck` : `sudo apt install shellcheck`.

## 7. Arborescence proposée

```
.
├── README.md
├── .gitlab-ci.yml          # job shellcheck
├── config/
│   └── variables.sh        # toutes les variables (noms étudiants, IPs, flavors, clés SSH...)
├── lib/
│   └── functions.sh        # fonctions communes (log, erreurs, création réseau/SG/VM...)
├── cloud-init/
│   └── *.yaml / templates  # user-data par rôle
├── deploy.sh               # ./deploy.sh <client>
├── destroy.sh              # ./destroy.sh <client>
└── docs/
    ├── SUJET.md
    ├── PROCEDURE.md
    └── TACHES.md
```

## 8. Documentation utile

- [OpenStack CLI](https://docs.openstack.org/python-openstackclient/latest/cli/command-list.html)
- [cloud-init](https://cloudinit.readthedocs.io/en/latest/)
- [GitLab CI/CD](https://docs.gitlab.com/ci/)
- [Shellcheck](https://www.shellcheck.net/)
