# Procédure détaillée, étape par étape

Chacun de nous deux réalise **toute** l'infrastructure de son côté, en suivant cette procédure du début à la fin.
Cochez les cases au fur et à mesure (dans votre copie locale ou dans les issues).

> Les commandes sont des **exemples pour comprendre et tester à la main**. Le script final doit les enchaîner automatiquement, sans aucune question à l'utilisateur, en lisant toutes les valeurs dans `config/variables.sh`.
> À l'oral, il faut savoir expliquer chaque ligne : prenez le temps de tester chaque commande à la main avant de l'automatiser.

## Sommaire

0. [Préparer son poste Windows 11 (WSL)](#étape-0--préparer-son-poste-windows-11-wsl)
1. [Accès à l'OpenStack de l'IUT](#étape-1--accès-à-lopenstack-de-liut)
2. [Récupérer le dépôt et créer l'arborescence](#étape-2--récupérer-le-dépôt-et-créer-larborescence)
3. [Clés SSH (à la main, pas par script)](#étape-3--clés-ssh-à-la-main-pas-par-script)
4. [Fichier de variables](#étape-4--fichier-de-variables-configvariablessh)
5. [Fichier de fonctions](#étape-5--fichier-de-fonctions-libfunctionssh)
6. [Réseau, sous-réseau, routeur](#étape-6--réseau-sous-réseau-routeur)
7. [Groupes de sécurité](#étape-7--groupes-de-sécurité-moindre-privilège)
8. [cloud-init](#étape-8--cloud-init)
9. [Ports, VMs et IP flottantes](#étape-9--ports-vms-et-ip-flottantes)
10. [Script deploy.sh](#étape-10--script-deploysh)
11. [Script destroy.sh](#étape-11--script-destroysh)
12. [Vérifications](#étape-12--vérifications)
13. [Pipeline GitLab CI Shellcheck](#étape-13--pipeline-gitlab-ci-shellcheck)
14. [README final et rendu](#étape-14--readme-final-et-rendu-avant-le-20122026)

---

## Étape 0 – Préparer son poste Windows 11 (WSL)

Les scripts sont en Bash : sous Windows, on travaille dans **WSL** (Linux intégré à Windows).

- [ ] Ouvrir **PowerShell en administrateur** et installer Debian :
  ```powershell
  wsl --install -d Debian
  ```
  Redémarrer si demandé, puis lancer « Debian » depuis le menu Démarrer et créer son utilisateur Linux.
- [ ] Dans le terminal Debian, installer les outils (le client OpenStack **depuis apt**, comme demandé) :
  ```bash
  sudo apt update && sudo apt install -y python3-openstackclient shellcheck git openssh-client
  openstack --version
  ```
- [ ] Configurer Git **avec son propre nom** (l'historique est noté) :
  ```bash
  git config --global user.name "Prénom Nom"
  git config --global user.email "adresse@exemple.fr"
  git config --global core.autocrlf input   # évite les fins de ligne Windows (\r) qui cassent Bash
  ```
- [ ] Travailler **dans le système de fichiers Linux** (`~/`), pas dans `/mnt/c/...` (plus lent et problèmes de droits/fins de ligne).
- [ ] Optionnel : VS Code + extension « WSL » (lancer `code .` depuis le terminal Debian) et extension « ShellCheck ».

## Étape 1 – Accès à l'OpenStack de l'IUT

- [ ] Se connecter à l'interface web OpenStack de l'IUT.
- [ ] **Identité > Identifiants d'application** > Créer : rôle **`member`**, secret **sans caractères spéciaux**.
- [ ] Télécharger le fichier **`openrc`** et le copier dans WSL, **hors du dépôt** (par ex. `~/openstack/app-cred-openrc.sh`) :
  ```bash
  mkdir -p ~/openstack
  cp /mnt/c/Users/<VotreNomWindows>/Downloads/*openrc*.sh ~/openstack/
  ```
- [ ] Charger les identifiants et tester :
  ```bash
  source ~/openstack/app-cred-*-openrc.sh
  openstack token issue          # doit afficher un jeton
  openstack image list | grep debian-13
  openstack flavor list          # vérifier m1.nano et m1.micro
  openstack network show 6f25282c-0ad5-4f3d-bba0-563d09c7f6b8   # réseau iwan
  ```
- [ ] ⚠️ Ne **jamais** committer ce fichier (il est dans `.gitignore`).

## Étape 2 – Récupérer le dépôt et créer l'arborescence

- [ ] Cloner le dépôt commun et créer sa branche :
  ```bash
  cd ~
  git clone https://github.com/BaptisteMonteil/sae5.02-piloter-un-projet-informatique.git
  cd sae5.02-piloter-un-projet-informatique
  git switch -c infra-<prenom>
  ```
- [ ] Créer l'arborescence :
  ```bash
  mkdir -p config lib cloud-init
  touch deploy.sh destroy.sh config/variables.sh lib/functions.sh .gitlab-ci.yml
  chmod +x deploy.sh destroy.sh
  ```
- [ ] Premier commit : `git add . && git commit -m "chore: crée l'arborescence du projet"`.

> Commitez **à chaque étape** qui marche (petits commits, messages clairs) : c'est noté.

## Étape 3 – Clés SSH (à la main, pas par script)

Le sujet interdit la génération automatique de clés par les scripts : on les génère **une fois à la main**, et on colle les **clés publiques** dans le fichier de variables.

- [ ] Générer une clé par utilisateur (ou au minimum une clé personnelle) :
  ```bash
  ssh-keygen -t ed25519 -f ~/.ssh/tp_ansible -C "ansible"
  ssh-keygen -t ed25519 -f ~/.ssh/tp_admin   -C "admin"
  ssh-keygen -t ed25519 -f ~/.ssh/tp_dev     -C "dev"
  cat ~/.ssh/tp_*.pub     # ce sont ces lignes qui vont dans variables.sh
  ```
- [ ] Ne jamais mettre les clés **privées** (fichiers sans `.pub`) dans le dépôt.

## Étape 4 – Fichier de variables `config/variables.sh`

**Toutes** les valeurs vont ici, aucune valeur en dur dans les autres scripts.

- [ ] Exemple de contenu :
  ```bash
  #!/usr/bin/env bash
  # Variables du déploiement (aucune valeur en dur dans les scripts)

  # Nommage : <etudiant1>.<etudiant2>.<client>.<role>
  STUDENT1="monteil"
  STUDENT2="nomcollegue"

  # OpenStack
  IMAGE="debian-13-generic-cloud-v2026.02"
  EXTERNAL_NETWORK_ID="6f25282c-0ad5-4f3d-bba0-563d09c7f6b8"   # iwan
  DNS_SERVER="10.26.255.253"
  SUBNET_CIDR="192.168.30.0/24"

  # VMs : rôle -> IP / flavor / IP flottante (oui/non)
  ROLES=("vm-recette" "vm-preprod" "vm-prod" "vm-backup")
  declare -A VM_IP=(     [vm-recette]="192.168.30.10" [vm-preprod]="192.168.30.11" [vm-prod]="192.168.30.12" [vm-backup]="192.168.30.13" )
  declare -A VM_FLAVOR=( [vm-recette]="m1.nano"       [vm-preprod]="m1.micro"      [vm-prod]="m1.micro"      [vm-backup]="m1.nano" )
  declare -A VM_FLOATING=( [vm-recette]="yes" [vm-preprod]="yes" [vm-prod]="yes" [vm-backup]="no" )

  # Paquets
  COMMON_PACKAGES=("vim" "git" "curl" "htop" "python3")
  WEB_PACKAGES=("nginx" "postgresql")
  BACKUP_PACKAGES=("rsync")

  # Clés SSH publiques (copiées depuis ~/.ssh/tp_*.pub)
  SSH_KEY_ANSIBLE="ssh-ed25519 AAAA... ansible"
  SSH_KEY_ADMIN="ssh-ed25519 AAAA... admin"
  SSH_KEY_DEV="ssh-ed25519 AAAA... dev"
  ```
- [ ] Commit : `feat: ajoute le fichier de variables`.

## Étape 5 – Fichier de fonctions `lib/functions.sh`

Fonctions réutilisables, appelées par `deploy.sh` et `destroy.sh`.

- [ ] Fonctions de base à écrire :
  - `log_info` / `log_error` : affichage horodaté (erreurs sur `stderr`) ;
  - `die` : affiche une erreur et quitte avec un code ≠ 0 ;
  - `check_args` : vérifie qu'il y a **exactement un paramètre** (le nom du client) et qu'il est valide (ex. `^[a-z0-9-]+$`) ;
  - `check_openstack` : vérifie que `openstack token issue` fonctionne (openrc chargé) ;
  - `resource_name <role>` : renvoie `${STUDENT1}.${STUDENT2}.${CLIENT}.<role>`.
- [ ] Exemple :
  ```bash
  resource_name() {
      local role="$1"
      echo "${STUDENT1}.${STUDENT2}.${CLIENT}.${role}"
  }
  ```
- [ ] Pour l'**idempotence** (relancer le script sans erreur) : tester l'existence avant de créer :
  ```bash
  openstack network show "$name" >/dev/null 2>&1 || openstack network create "$name"
  ```
- [ ] Récupérer un ID proprement : `openstack ... -f value -c id`.

## Étape 6 – Réseau, sous-réseau, routeur

Rôles proposés pour le nommage : `network`, `subnet`, `router`.

- [ ] Réseau :
  ```bash
  openstack network create "$(resource_name network)"
  ```
- [ ] Sous-réseau 192.168.30.0/24 avec le DNS :
  ```bash
  openstack subnet create "$(resource_name subnet)" \
      --network "$(resource_name network)" \
      --subnet-range "$SUBNET_CIDR" \
      --dns-nameserver "$DNS_SERVER"
  ```
- [ ] Routeur vers `iwan` :
  ```bash
  openstack router create "$(resource_name router)"
  openstack router set "$(resource_name router)" --external-gateway "$EXTERNAL_NETWORK_ID"
  openstack router add subnet "$(resource_name router)" "$(resource_name subnet)"
  ```
- [ ] Vérifier : `openstack router show "$(resource_name router)"`.

## Étape 7 – Groupes de sécurité (moindre privilège)

Un groupe par profil. Les règles **sortantes** (egress) sont créées automatiquement ; on ajoute seulement les règles **entrantes**.

| Groupe (rôle) | Règles entrantes |
|---|---|
| `sg-recette` et `sg-preprod` | TCP 22, 80, 443, 5432 + ICMP depuis `0.0.0.0/0` |
| `sg-prod` | TCP 22, 80, 443 + ICMP depuis `0.0.0.0/0` (**pas** 5432) |
| `sg-backup` | TCP 22 + ICMP **uniquement** depuis 192.168.30.10, .11 et .12 |

- [ ] Exemple pour une règle :
  ```bash
  sg="$(resource_name sg-prod)"
  openstack security group create "$sg"
  for port in 22 80 443; do
      openstack security group rule create "$sg" --ingress --protocol tcp --dst-port "$port" --remote-ip 0.0.0.0/0
  done
  openstack security group rule create "$sg" --ingress --protocol icmp --remote-ip 0.0.0.0/0
  ```
- [ ] Pour `sg-backup` : une règle SSH et une ICMP **par IP source** `192.168.30.10/32`, `.11/32`, `.12/32` (ou `--remote-group` vers les groupes des 3 autres VMs).
- [ ] ⚠️ Ne pas attacher le groupe `default` aux VMs (il autorise trop de choses) : on précise nous-mêmes le groupe sur chaque port.
- [ ] Faire une boucle / fonction plutôt que copier-coller (modularité notée).

## Étape 8 – cloud-init

Un fichier `user-data` par VM, généré par le script à partir des variables (heredoc Bash ou modèle + `sed`/`envsubst`).

- [ ] Ce que chaque `user-data` doit contenir :
  - `hostname:` = rôle sans `vm-` (`recette`, `preprod`, `prod`, `backup`) ;
  - `package_update: true` et `package_upgrade: true` (mise à jour au premier démarrage) ;
  - `packages:` = paquets communs + paquets du rôle ;
  - `users:` = `ansible`, `admin`, (`dev` selon la VM), avec leur clé publique.
- [ ] Exemple pour **vm-recette** :
  ```yaml
  #cloud-config
  hostname: recette
  package_update: true
  package_upgrade: true
  packages: [vim, git, curl, htop, python3, nginx, postgresql]
  users:
    - name: ansible
      shell: /bin/bash
      sudo: "ALL=(ALL) NOPASSWD:ALL"
      ssh_authorized_keys: ["ssh-ed25519 AAAA... ansible"]
    - name: admin
      shell: /bin/bash
      sudo: "ALL=(ALL) NOPASSWD:ALL"
      ssh_authorized_keys: ["ssh-ed25519 AAAA... admin"]
    - name: dev
      shell: /bin/bash
      sudo: "ALL=(ALL) NOPASSWD:ALL"
      ssh_authorized_keys: ["ssh-ed25519 AAAA... dev"]
  ```
- [ ] Différences par VM pour `dev` :
  | VM | `dev` |
  |---|---|
  | recette | présent **avec** `sudo: "ALL=(ALL) NOPASSWD:ALL"` |
  | preprod, prod | présent **sans** ligne `sudo` |
  | backup | **pas d'utilisateur `dev`** |
- [ ] Paquets : `nginx` + `postgresql` sur recette/preprod/prod, `rsync` sur backup.
- [ ] Valider un fichier généré : `cloud-init schema --config-file user-data-recette.yaml` (une fois sur une VM ou en local si cloud-init est installé).

## Étape 9 – Ports, VMs et IP flottantes

On crée d'abord un **port** avec l'IP fixe et le bon groupe de sécurité, puis la VM sur ce port.

- [ ] Port avec IP fixe (rôle `port-<vm>`) :
  ```bash
  openstack port create "$(resource_name port-vm-recette)" \
      --network "$(resource_name network)" \
      --fixed-ip subnet="$(resource_name subnet)",ip-address=192.168.30.10 \
      --security-group "$(resource_name sg-recette)"
  ```
- [ ] VM :
  ```bash
  openstack server create "$(resource_name vm-recette)" \
      --image "$IMAGE" \
      --flavor "${VM_FLAVOR[vm-recette]}" \
      --port "$(resource_name port-vm-recette)" \
      --user-data "/tmp/user-data-recette.yaml" \
      --wait
  ```
- [ ] IP flottante (**sauf vm-backup**). Une IP flottante n'a pas de nom : on la repère par sa **description** :
  ```bash
  fip=$(openstack floating ip create "$EXTERNAL_NETWORK_ID" \
        --description "$(resource_name fip-vm-recette)" -f value -c floating_ip_address)
  openstack server add floating ip "$(resource_name vm-recette)" "$fip"
  ```
- [ ] Afficher à la fin un récapitulatif : nom de chaque VM, IP fixe, IP flottante.

## Étape 10 – Script `deploy.sh`

- [ ] Structure :
  ```bash
  #!/usr/bin/env bash
  # Déploie toute l'infrastructure d'un client : ./deploy.sh <nomDuClient>
  set -euo pipefail

  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # shellcheck source=config/variables.sh
  source "${SCRIPT_DIR}/config/variables.sh"
  # shellcheck source=lib/functions.sh
  source "${SCRIPT_DIR}/lib/functions.sh"

  check_args "$@"
  CLIENT="$1"
  check_openstack

  create_network
  create_security_groups
  for role in "${ROLES[@]}"; do
      create_vm "$role"
  done
  print_summary
  ```
- [ ] Gestion d'erreurs : `set -euo pipefail`, messages clairs, code de retour ≠ 0 en cas d'échec, `trap` éventuel pour signaler l'étape qui a échoué.
- [ ] Tester : `./deploy.sh test-<prenom>` (utilisez un nom de client différent de votre binôme si vous êtes sur le même projet OpenStack, pour ne pas entrer en collision).

## Étape 11 – Script `destroy.sh`

Même paramètre, supprime **tout** dans l'ordre inverse des dépendances, sans erreur si une ressource n'existe déjà plus.

- [ ] Ordre de suppression :
  1. IP flottantes (retrouvées par leur description) : `openstack floating ip list --long -f value -c ID -c Description` puis `openstack floating ip delete <id>` ;
  2. VMs : `openstack server delete --wait <nom>` ;
  3. ports : `openstack port delete <nom>` ;
  4. routeur : `openstack router remove subnet <routeur> <subnet>`, `openstack router unset --external-gateway <routeur>`, `openstack router delete <routeur>` ;
  5. sous-réseau puis réseau : `openstack subnet delete`, `openstack network delete` ;
  6. groupes de sécurité : `openstack security group delete`.
- [ ] Vérifier qu'il ne reste rien : `openstack server list`, `openstack network list`, `openstack security group list`, `openstack floating ip list`, `openstack router list`.

## Étape 12 – Vérifications

- [ ] Attendre la fin de cloud-init (quelques minutes), puis :
  ```bash
  ssh -i ~/.ssh/tp_admin admin@<IP_flottante_recette>
  hostname                      # -> recette
  cloud-init status             # -> done
  dpkg -l nginx postgresql vim git curl htop python3 | grep ^ii
  sudo -n true && echo "sudo OK"
  ```
- [ ] Droits de `dev` :
  - recette : `sudo -n true` fonctionne ;
  - preprod / prod : connexion OK, `sudo -n true` **échoue** ;
  - backup : connexion **refusée**.
- [ ] Accès à vm-backup **par rebond** (ne marche pas en direct, pas d'IP flottante) :
  ```bash
  ssh -i ~/.ssh/tp_admin -J admin@<IP_flottante_prod> admin@192.168.30.13
  ```
  (ou `~/.ssh/config` avec `ProxyJump`). Avec `-J`, la clé doit aussi être acceptée sur la VM de rebond ; si besoin utiliser `ssh-agent` (`eval "$(ssh-agent)"; ssh-add ~/.ssh/tp_admin`).
- [ ] Règles réseau : `ping` OK vers les 3 IP flottantes, port 5432 ouvert sur recette/preprod mais **fermé** sur prod (`nc -zv <ip> 5432`), et vm-backup joignable en SSH uniquement depuis les 3 VMs.
- [ ] Nommage : toutes les ressources sont en `<etudiant1>.<etudiant2>.<client>.<role>`.
- [ ] Lancer `./destroy.sh <client>` puis vérifier que **tout** a disparu.

## Étape 13 – Pipeline GitLab CI Shellcheck

- [ ] Vérifier en local d'abord :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/variables.sh lib/functions.sh
  ```
- [ ] `.gitlab-ci.yml` (runners partagés gitlab.com) :
  ```yaml
  stages:
    - lint

  shellcheck:
    stage: lint
    image: koalaman/shellcheck-alpine:stable
    script:
      - shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  ```
- [ ] Après un push sur GitLab : **CI/CD > Pipelines**, le job doit être vert.

## Étape 14 – README final et rendu (avant le 20/12/2026)

- [ ] Créer sur **gitlab.com** un dépôt **privé** dont le nom contient **vos deux noms** (ex. `tp-cloud-monteil-collegue`).
- [ ] **Manage > Members** : ajouter le formateur avec le rôle **Developer**, et ajouter son binôme.
- [ ] Ajouter GitLab comme second remote et pousser :
  ```bash
  git remote add gitlab https://gitlab.com/<compte>/<depot>.git
  git push gitlab main
  ```
- [ ] README final (critères notés) : **objectif**, **prérequis** (WSL/Linux, client OpenStack, openrc, clés SSH), **utilisation** (`./deploy.sh <client>`, `./destroy.sh <client>`, accès SSH par rebond), **répartition du travail**.
- [ ] Paragraphe **IA générative** si utilisée : outil(s), pour quoi faire, méthode de travail.
- [ ] Dernier push **au plus tard le 20 décembre 2026**, pipeline vert.
- [ ] Préparer l'oral : chacun doit pouvoir expliquer **tout** le code.
