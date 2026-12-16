# Répartition des tâches

Chaque tâche a aussi son **issue GitHub** : on s'assigne l'issue quand on commence, et on la ferme via la Pull Request (`Closes #N`).
Proposition de répartition équilibrée (à ajuster ensemble). L'oral porte sur la répartition **et** sur la maîtrise de tout le code : relisez le travail de l'autre.

Légende : ⬜ à faire · 🟨 en cours · ✅ terminé

## Étudiant 1 — Réseau, sécurité, orchestration

| # | Tâche | État |
|---|---|---|
| 1 | Accès OpenStack : identifiants d'application, `openrc`, client CLI (chacun le fait pour soi) | ⬜ |
| 2 | `config/variables.sh` : noms étudiants, client, image, flavors, IPs, réseau `iwan`, DNS, clés SSH | ⬜ |
| 3 | `lib/functions.sh` : fonctions communes (log, gestion d'erreurs, vérif. paramètre, nommage `<e1>.<e2>.<client>.<rôle>`) | ⬜ |
| 4 | Réseau : network + subnet 192.168.30.0/24 (DNS 10.26.255.253) + routeur vers `iwan` | ⬜ |
| 5 | Groupes de sécurité (moindre privilège) : recette/preprod, prod, backup (depuis les 3 VMs seulement) | ⬜ |
| 6 | `destroy.sh <client>` : suppression complète et dans le bon ordre (IP flottantes, VMs, ports, routeur, subnet, réseau, SG, keypair) | ⬜ |

## Étudiant 2 — VMs, cloud-init, CI

| # | Tâche | État |
|---|---|---|
| 7 | cloud-init commun : mise à jour, paquets communs, hostname, utilisateurs `ansible`/`admin`/`dev`, sudo sans mot de passe, clés SSH | ⬜ |
| 8 | cloud-init par rôle : nginx + postgresql (recette/preprod/prod), rsync (backup), droits de `dev` selon la VM | ⬜ |
| 9 | Création des 4 VMs (IP fixes, flavors) + IP flottantes (sauf backup) | ⬜ |
| 10 | Accès SSH à vm-backup par rebond (ProxyJump) + doc dans le readme | ⬜ |
| 11 | `.gitlab-ci.yml` : job Shellcheck à chaque push (runners partagés) | ⬜ |

## Ensemble

| # | Tâche | État |
|---|---|---|
| 12 | `deploy.sh <client>` : assemblage de toutes les étapes, test de bout en bout | ⬜ |
| 13 | Tests : déploiement complet puis suppression complète, vérif. des règles réseau et des droits utilisateurs | ⬜ |
| 14 | README final (objectif, prérequis, utilisation, paragraphe IA générative) | ⬜ |
| 15 | Dépôt **privé gitlab.com** avec les deux noms, formateur ajouté en « développeur », dernier push avant le **20/12/2026** | ⬜ |
