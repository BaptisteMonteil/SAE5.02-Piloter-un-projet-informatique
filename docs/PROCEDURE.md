# Procédure détaillée, étape par étape

Chacun de nous deux réalise **toute** l'infrastructure de son côté, en suivant cette procédure du début à la fin.
Cochez les cases au fur et à mesure (dans votre copie locale ou dans les issues).

> Les commandes sont des **exemples pour comprendre et tester à la main**. Le script final doit les enchaîner automatiquement, sans aucune question à l'utilisateur, en lisant toutes les valeurs dans `config/variables.sh`.
> À l'oral, il faut savoir expliquer chaque ligne : prenez le temps de tester chaque commande à la main avant de l'automatiser.

## Règles de code demandées par le formateur

- **Scripts entièrement en anglais** : noms de fichiers, variables, fonctions, messages affichés et commentaires.
- **Fonctions au nom explicite**, qui disent ce qu'elles font : `create_security_group`, `attach_floating_ip`, `delete_router`… (pas de `f1`, `do_stuff`, `creer_reseau`).
- **Pas de commentaire inutile** qui répète le nom de la fonction ou la ligne de code :
  ```bash
  # ❌ À éviter
  create_network() {   # Create the network
      ...
  }

  # ✅ Le nom suffit : pas de commentaire
  create_network() {
      ...
  }

  # ✅ Commentaire utile : il explique un POURQUOI qui ne se lit pas dans le code
  # Floating IPs cannot be named, so they are tracked by their description.
  ```
- **Ne pas toucher à la configuration SSH de l'utilisateur** : les scripts et la procédure ne modifient ni `~/.ssh/config`, ni les clés de `~/.ssh`, ni l'agent SSH. Les options nécessaires sont passées directement sur la ligne de commande `ssh`.

## Sommaire

0. [Préparer son poste Windows 11 (WSL)](#étape-0--préparer-son-poste-windows-11-wsl)
1. [Accès à l'OpenStack de l'IUT](#étape-1--accès-à-lopenstack-de-liut)
2. [Récupérer le dépôt GitLab et créer l'arborescence](#étape-2--récupérer-le-dépôt-gitlab-et-créer-larborescence)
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
15. [Plan de commits](#plan-de-commits) : quand commiter et avec quel message (en anglais)

---

## Étape 0 – Préparer son poste Windows 11 (WSL)

Les scripts sont en Bash : sous Windows, on travaille dans **WSL** (déjà installé sur nos machines).

- [x] Ouvrir WSL : touche Windows, taper `wsl` puis Entrée. Ou depuis PowerShell / le Terminal Windows :
  ```powershell
  wsl ~
  ```
  (`wsl -l -v` liste les distributions installées, `wsl -d <NomDistribution> ~` en ouvre une précise.)
- [x] Dans le terminal WSL, installer les outils (le client OpenStack **depuis apt**, comme demandé) :
  ```bash
  sudo apt update && sudo apt install -y python3-openstackclient shellcheck git openssh-client
  openstack --version
  ```
- [x] Configurer Git **avec son propre nom** (l'historique est noté) :
  ```bash
  git config --global user.name "Prénom Nom"
  git config --global user.email "adresse@exemple.fr"
  git config --global core.autocrlf input   # évite les fins de ligne Windows (\r) qui cassent Bash
  ```
- [x] Travailler **dans le système de fichiers Linux** (`~/`), pas dans `/mnt/c/...` (plus lent et problèmes de droits/fins de ligne).
- [x] Optionnel : VS Code + extension « WSL » (lancer `code .` depuis le terminal WSL) et extension « ShellCheck ».

## Étape 1 – Accès à l'OpenStack de l'IUT

- [x] Se connecter à l'interface web OpenStack de l'IUT.
- [x] **Identité > Identifiants d'application** > Créer : rôle **`member`**, secret **sans caractères spéciaux**.
- [x] Télécharger le fichier **`openrc`** et le copier dans WSL, **hors du dépôt** (par ex. `~/openstack/app-cred-openrc.sh`) :
  ```bash
  mkdir -p ~/openstack
  cp /mnt/c/Users/<VotreNomWindows>/Downloads/*openrc*.sh ~/openstack/
  ```
- [x] Charger les identifiants et tester :
  ```bash
  source ~/openstack/app-cred-*-openrc.sh
  openstack token issue          # doit afficher un jeton
  openstack image list | grep debian-13
  openstack flavor list          # vérifier m1.nano et m1.micro
  openstack network show 6f25282c-0ad5-4f3d-bba0-563d09c7f6b8   # réseau iwan
  ```
- [x] ⚠️ Ne **jamais** committer ce fichier (il est dans `.gitignore`).

## Étape 2 – Récupérer le dépôt GitLab et créer l'arborescence

Deux dépôts, deux usages :

| Dépôt | Usage | Accès |
|---|---|---|
| **GitLab** [`BaptisteMonteil/monteil-langard_tp-devops`](https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops) | **Le rendu** : tout le code (scripts, variables, CI, README). C'est **le seul** où l'on commite le code. | privé : nous deux + le formateur |
| GitHub `sae5.02-piloter-un-projet-informatique` | Nos notes : sujet, procédure, suivi des tâches. **Aucun code ici.** | nous deux |

### 2.1 Créer son jeton d'accès GitLab (chacun le sien)

On pousse en **HTTPS avec un jeton** : pas besoin de clé SSH, donc on ne touche pas à la config SSH. Le jeton remplace le mot de passe GitLab dans Git.

- [x] Sur gitlab.com : avatar en haut à gauche > **Edit profile** > menu de gauche **Access > Personal access tokens** (ou directement <https://gitlab.com/-/user_settings/personal_access_tokens>).
- [x] Dans le cadre « Personal access tokens », cliquer sur la flèche de **Generate token** et choisir **Legacy token** (le plus simple ; « Fine-grained token » est en bêta).
- [x] Remplir le formulaire :
  | Champ | Valeur |
  |---|---|
  | Token name | `tp-devops-wsl` |
  | Description | `Git push from WSL for the TP DevOps` (facultatif) |
  | Expiration date | `2026-12-31` (après le rendu du 20/12) |
  | Scopes | cocher **`read_repository`** et **`write_repository`**, rien d'autre |
- [x] Cliquer sur **Generate token** (ou **Create token**) en bas, puis **copier le jeton** (`glpat-...`) tout de suite : GitLab ne l'affiche **qu'une seule fois**. Le garder dans un gestionnaire de mots de passe, jamais dans le dépôt.
- [x] Si le jeton est perdu : le révoquer sur la même page et en générer un nouveau.

### 2.2 Cloner le dépôt GitLab

- [x] Dans WSL, configurer Git pour mémoriser le jeton (sinon il est redemandé à chaque `push`) :
  ```bash
  git config --global credential.helper store
  ```
  Il est alors enregistré en clair dans `~/.git-credentials` (hors du dépôt).
- [x] Cloner (le dépôt contient seulement un `README.md` pour l'instant) :
  ```bash
  cd ~
  git clone https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops.git
  cd monteil-langard_tp-devops
  ```
  À la demande : **Username** = votre nom d'utilisateur GitLab, **Password** = le jeton `glpat-...` (rien ne s'affiche quand on le colle, c'est normal ; clic droit pour coller dans le terminal).
- [x] Vérifier : `git remote -v` doit afficher l'URL gitlab.com, et `git log --oneline` le commit du README.

### 2.3 Branche et arborescence

- [ ] **Organisation des branches** : chacun réalise toute son infra, donc chacun travaille sur **sa propre branche**, et on fusionne dans `main` par **merge request** (l'autre relit avant de fusionner) :
  ```bash
  git switch -c monteil      # ou : git switch -c langard
  ```
- [ ] Créer l'arborescence et les fichiers, **chacun avec son shebang** en 1re ligne (sinon Shellcheck renvoie l'erreur SC2148) :
  ```bash
  mkdir -p config lib
  for script in deploy.sh destroy.sh config/variables.sh lib/functions.sh; do
      printf '#!/usr/bin/env bash\n' > "$script"
  done
  chmod +x deploy.sh destroy.sh
  printf '%s\n' '*openrc*' 'clouds.yaml' '*.pem' '*.key' 'id_*' > .gitignore
  printf '%s\n' '*.sh text eol=lf' '*.yml text eol=lf' '*.yaml text eol=lf' > .gitattributes
  ```
- [ ] Le fichier `.gitlab-ci.yml` n'est **pas** créé maintenant (un fichier CI vide fait échouer le pipeline) : il arrive à l'étape 13. S'il existe déjà vide, ne pas l'ajouter au commit.
- [ ] Vérifier puis faire le **commit n°1** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add .gitignore .gitattributes deploy.sh destroy.sh config lib
  git commit -m "chore: add project structure and git settings"
  git push -u origin monteil
  ```
  (`langard` à la place de `monteil` pour ton collègue.) Shellcheck ne doit rien afficher.

> On commite **à la fin de chaque étape qui fonctionne**, jamais du code qui casse Shellcheck. Le nombre, le contenu et les messages des commits sont notés, ainsi que la répartition du travail entre nous deux.

## Étape 3 – Clés SSH (à la main, pas par script)

Le sujet interdit la génération automatique de clés par les scripts : on les génère **une fois à la main**, et on colle les **clés publiques** dans le fichier de variables.
Pour ne pas toucher à la config SSH de l'utilisateur, ces clés sont rangées dans un **dossier dédié au TP**, hors de `~/.ssh` et hors du dépôt.

- [ ] Générer une clé par utilisateur :
  ```bash
  mkdir -p ~/tp-cloud-keys && chmod 700 ~/tp-cloud-keys
  ssh-keygen -t ed25519 -f ~/tp-cloud-keys/ansible -C "ansible"
  ssh-keygen -t ed25519 -f ~/tp-cloud-keys/admin   -C "admin"
  ssh-keygen -t ed25519 -f ~/tp-cloud-keys/dev     -C "dev"
  cat ~/tp-cloud-keys/*.pub
  ```
  Ce sont les lignes affichées par `cat` qui vont dans `variables.sh`.
- [ ] Ne jamais mettre les clés **privées** (fichiers sans `.pub`) dans le dépôt.

## Étape 4 – Fichier de variables `config/variables.sh`

**Toutes** les valeurs vont ici, aucune valeur en dur dans les autres scripts.

- [ ] Exemple de contenu :
  ```bash
  #!/usr/bin/env bash
  # shellcheck disable=SC2034

  STUDENT1_NAME="monteil"
  STUDENT2_NAME="langard"

  IMAGE_NAME="debian-13-generic-cloud-v2026.02"
  EXTERNAL_NETWORK_ID="6f25282c-0ad5-4f3d-bba0-563d09c7f6b8"
  DNS_SERVER="10.26.255.253"
  SUBNET_CIDR="192.168.30.0/24"

  VM_ROLES=("vm-recette" "vm-preprod" "vm-prod" "vm-backup")
  declare -A VM_FIXED_IP=(       [vm-recette]="192.168.30.10" [vm-preprod]="192.168.30.11" [vm-prod]="192.168.30.12" [vm-backup]="192.168.30.13" )
  declare -A VM_FLAVOR=(         [vm-recette]="m1.nano"       [vm-preprod]="m1.micro"      [vm-prod]="m1.micro"      [vm-backup]="m1.nano" )
  declare -A VM_HAS_FLOATING_IP=( [vm-recette]="true" [vm-preprod]="true" [vm-prod]="true" [vm-backup]="false" )

  COMMON_PACKAGES=("vim" "git" "curl" "htop" "python3")
  WEB_SERVER_PACKAGES=("nginx" "postgresql")
  BACKUP_SERVER_PACKAGES=("rsync")

  ANSIBLE_SSH_PUBLIC_KEY="ssh-ed25519 AAAA... ansible"
  ADMIN_SSH_PUBLIC_KEY="ssh-ed25519 AAAA... admin"
  DEV_SSH_PUBLIC_KEY="ssh-ed25519 AAAA... dev"
  ```
  Les noms de variables sont assez explicites pour se passer de commentaires.

  La ligne `# shellcheck disable=SC2034` (juste sous le shebang) est **obligatoire** : sans elle, Shellcheck signale chaque variable comme « inutilisée » (SC2034), car elles ne servent que dans les scripts qui chargent ce fichier avec `source`. Le pipeline CI échouerait.
- [ ] **Commit n°2** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add config/variables.sh
  git commit -m "feat(config): add deployment variables"
  git push
  ```

## Étape 5 – Fichier de fonctions `lib/functions.sh`

Fonctions réutilisables, appelées par `deploy.sh` et `destroy.sh`. Noms **en anglais**, verbe + objet, qui disent exactement ce que fait la fonction.

- [ ] Fonctions de base à écrire :
  | Fonction | Rôle |
  |---|---|
  | `log_info` / `log_error` | affichage horodaté (erreurs sur `stderr`) |
  | `exit_with_error` | affiche une erreur et quitte avec un code ≠ 0 |
  | `check_client_name_argument` | vérifie qu'il y a **exactement un paramètre** valide (ex. `^[a-z0-9-]+$`) |
  | `check_openstack_credentials` | vérifie que `openstack token issue` fonctionne (openrc chargé) |
  | `build_resource_name <role>` | renvoie `<etudiant1>.<etudiant2>.<client>.<role>` |
  | `resource_exists <type> <name>` | teste si une ressource existe déjà |
- [ ] Exemple :
  ```bash
  build_resource_name() {
      local role="$1"
      echo "${STUDENT1_NAME}.${STUDENT2_NAME}.${CLIENT_NAME}.${role}"
  }

  resource_exists() {
      local resource_type="$1"
      local resource_name="$2"
      openstack "$resource_type" show "$resource_name" >/dev/null 2>&1
  }
  ```
- [ ] **Idempotence** (relancer le script sans erreur) : `resource_exists network "$network_name" || openstack network create "$network_name"`.
- [ ] Récupérer un ID proprement : `openstack ... -f value -c id`.

- [ ] **Commit n°3** – Quand log/erreurs/vérifications marchent :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(lib): add logging and input validation functions"
  git push
  ```
- [ ] **Commit n°4** – Quand le nommage et resource_exists marchent :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(lib): add resource naming and existence helpers"
  git push
  ```

## Étape 6 – Réseau, sous-réseau, routeur

Fonctions : `create_network`, `create_subnet`, `create_router`. Rôles pour le nommage : `network`, `subnet`, `router`.

- [ ] Exemple :
  ```bash
  create_network() {
      local network_name
      network_name="$(build_resource_name network)"
      resource_exists network "$network_name" && return 0
      log_info "Creating network ${network_name}"
      openstack network create "$network_name" >/dev/null
  }

  create_subnet() {
      openstack subnet create "$(build_resource_name subnet)" \
          --network "$(build_resource_name network)" \
          --subnet-range "$SUBNET_CIDR" \
          --dns-nameserver "$DNS_SERVER" >/dev/null
  }

  create_router() {
      local router_name
      router_name="$(build_resource_name router)"
      openstack router create "$router_name" >/dev/null
      openstack router set "$router_name" --external-gateway "$EXTERNAL_NETWORK_ID"
      openstack router add subnet "$router_name" "$(build_resource_name subnet)"
  }
  ```
- [ ] Vérifier : `openstack router show <nom-du-routeur>`.

- [ ] **Commit n°5** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(network): create network, subnet and router"
  git push
  ```

## Étape 7 – Groupes de sécurité (moindre privilège)

Fonctions : `create_security_group`, `allow_ingress_tcp_port`, `allow_ingress_icmp`, et `create_security_groups` qui crée les 4 groupes. Un groupe par VM. Les règles **sortantes** sont créées automatiquement ; on ajoute seulement les règles **entrantes**.

| Groupe (rôle) | Règles entrantes |
|---|---|
| `sg-recette` et `sg-preprod` | TCP 22, 80, 443, 5432 + ICMP depuis `0.0.0.0/0` |
| `sg-prod` | TCP 22, 80, 443 + ICMP depuis `0.0.0.0/0` (**pas** 5432) |
| `sg-backup` | TCP 22 + ICMP **uniquement** depuis 192.168.30.10, .11 et .12 |

- [ ] Exemple :
  ```bash
  allow_ingress_tcp_port() {
      local security_group="$1"
      local port="$2"
      local source_cidr="$3"
      openstack security group rule create "$security_group" \
          --ingress --protocol tcp --dst-port "$port" --remote-ip "$source_cidr" >/dev/null
  }

  allow_ingress_icmp() {
      local security_group="$1"
      local source_cidr="$2"
      openstack security group rule create "$security_group" \
          --ingress --protocol icmp --remote-ip "$source_cidr" >/dev/null
  }
  ```
  Puis par exemple pour prod : boucle `for port in 22 80 443` sur `allow_ingress_tcp_port`, et `allow_ingress_icmp "$security_group" 0.0.0.0/0`.
- [ ] Pour `sg-backup` : SSH et ICMP **par IP source** `192.168.30.10/32`, `.11/32`, `.12/32` (ou `--remote-group` vers les groupes des 3 autres VMs).
- [ ] ⚠️ Ne pas attacher le groupe `default` aux VMs (il autorise trop de choses) : le groupe est précisé sur chaque port.
- [ ] Les ports autorisés peuvent aussi aller dans `variables.sh` (ex. `WEB_TCP_PORTS=(22 80 443)`).

- [ ] **Commit n°6** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh config/variables.sh
  git commit -m "feat(security): add least-privilege security groups"
  git push
  ```

## Étape 8 – cloud-init

Fonction : `generate_cloud_init_user_data <role>`, qui écrit un fichier `user-data` par VM à partir des variables (heredoc Bash) dans un dossier temporaire (`mktemp -d`).

- [ ] Ce que chaque `user-data` doit contenir :
  - `hostname:` = rôle sans `vm-` (`recette`, `preprod`, `prod`, `backup`), en Bash : `"${role#vm-}"` ;
  - `package_update: true` et `package_upgrade: true` (mise à jour au premier démarrage) ;
  - `packages:` = paquets communs + paquets du rôle ;
  - `users:` = `ansible`, `admin`, (`dev` selon la VM), avec leur clé publique.
- [ ] Exemple de résultat pour **vm-recette** :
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
- [ ] Différences par VM pour `dev` (fonction possible : `build_dev_user_entry <role>`) :
  | VM | `dev` |
  |---|---|
  | recette | présent **avec** `sudo: "ALL=(ALL) NOPASSWD:ALL"` |
  | preprod, prod | présent **sans** ligne `sudo` |
  | backup | **pas d'utilisateur `dev`** |
- [ ] Paquets : `nginx` + `postgresql` sur recette/preprod/prod, `rsync` sur backup.
- [ ] Valider un fichier généré sur une VM : `sudo cloud-init schema --system`.

- [ ] **Commit n°7** – Quand le user-data de base est généré :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(cloud-init): generate user-data for each VM"
  git push
  ```
- [ ] **Commit n°8** – Quand les droits de dev sont en place :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(cloud-init): set dev user permissions per environment"
  git push
  ```

## Étape 9 – Ports, VMs et IP flottantes

Fonctions : `create_port_with_fixed_ip`, `create_server`, `attach_floating_ip`, `create_virtual_machine <role>` (qui appelle les trois).

- [ ] Port avec IP fixe et groupe de sécurité :
  ```bash
  create_port_with_fixed_ip() {
      local role="$1"
      openstack port create "$(build_resource_name "port-${role}")" \
          --network "$(build_resource_name network)" \
          --fixed-ip subnet="$(build_resource_name subnet)",ip-address="${VM_FIXED_IP[$role]}" \
          --security-group "$(build_resource_name "sg-${role#vm-}")" >/dev/null
  }
  ```
- [ ] VM sur ce port :
  ```bash
  create_server() {
      local role="$1"
      local user_data_file="$2"
      openstack server create "$(build_resource_name "$role")" \
          --image "$IMAGE_NAME" \
          --flavor "${VM_FLAVOR[$role]}" \
          --port "$(build_resource_name "port-${role}")" \
          --user-data "$user_data_file" \
          --wait >/dev/null
  }
  ```
- [ ] IP flottante (**sauf vm-backup**, cf. `VM_HAS_FLOATING_IP`) :
  ```bash
  attach_floating_ip() {
      local role="$1"
      local floating_ip
      # Floating IPs cannot be named, so they are tracked by their description.
      floating_ip="$(openstack floating ip create "$EXTERNAL_NETWORK_ID" \
          --description "$(build_resource_name "fip-${role}")" -f value -c floating_ip_address)"
      openstack server add floating ip "$(build_resource_name "$role")" "$floating_ip"
  }
  ```
- [ ] Fonction `print_deployment_summary` : nom de chaque VM, IP fixe, IP flottante.

- [ ] **Commit n°9** – Quand les VMs démarrent sur leurs ports :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(compute): create ports with fixed IPs and servers"
  git push
  ```
- [ ] **Commit n°10** – Quand les IP flottantes sont attachées :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add lib/functions.sh
  git commit -m "feat(compute): attach floating IPs except on backup"
  git push
  ```

## Étape 10 – Script `deploy.sh`

- [ ] Structure (le script principal se lit comme une liste d'étapes, sans commentaire) :
  ```bash
  #!/usr/bin/env bash
  set -euo pipefail

  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # shellcheck source=config/variables.sh
  source "${SCRIPT_DIR}/config/variables.sh"
  # shellcheck source=lib/functions.sh
  source "${SCRIPT_DIR}/lib/functions.sh"

  check_client_name_argument "$@"
  CLIENT_NAME="$1"
  check_openstack_credentials

  create_network
  create_subnet
  create_router
  create_security_groups
  for role in "${VM_ROLES[@]}"; do
      create_virtual_machine "$role"
  done
  print_deployment_summary
  ```
- [ ] Gestion d'erreurs : `set -euo pipefail`, messages clairs en anglais, code de retour ≠ 0 en cas d'échec, `trap '...' ERR` éventuel pour signaler l'étape qui a échoué.
- [ ] Tester : `./deploy.sh test-<prenom>` (utilisez un nom de client différent de votre binôme si vous êtes sur le même projet OpenStack).

- [ ] **Commit n°11** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add deploy.sh
  git commit -m "feat: add deploy script"
  git push
  ```

## Étape 11 – Script `destroy.sh`

Même paramètre, supprime **tout** dans l'ordre inverse des dépendances, sans erreur si une ressource n'existe déjà plus.
Fonctions : `delete_floating_ips`, `delete_servers`, `delete_ports`, `delete_router`, `delete_subnet`, `delete_network`, `delete_security_groups`.

- [ ] Ordre de suppression :
  1. IP flottantes (retrouvées par leur description) : `openstack floating ip list --long -f value -c ID -c Description` puis `openstack floating ip delete <id>` ;
  2. VMs : `openstack server delete --wait <nom>` ;
  3. ports : `openstack port delete <nom>` ;
  4. routeur : `openstack router remove subnet <routeur> <subnet>`, `openstack router unset --external-gateway <routeur>`, `openstack router delete <routeur>` ;
  5. sous-réseau puis réseau : `openstack subnet delete`, `openstack network delete` ;
  6. groupes de sécurité : `openstack security group delete`.
- [ ] Vérifier qu'il ne reste rien : `openstack server list`, `openstack network list`, `openstack security group list`, `openstack floating ip list`, `openstack router list`.

- [ ] **Commit n°12** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add destroy.sh lib/functions.sh
  git commit -m "feat: add destroy script"
  git push
  ```

## Étape 12 – Vérifications

Toutes les options SSH sont passées en ligne de commande : on ne modifie **pas** `~/.ssh/config` ni l'agent SSH.
Pour ne pas non plus remplir `~/.ssh/known_hosts` avec les VMs de test, on peut ajouter `-o UserKnownHostsFile=$HOME/tp-cloud-keys/known_hosts` à chaque commande `ssh`.

- [ ] Attendre la fin de cloud-init (quelques minutes), puis :
  ```bash
  ssh -i ~/tp-cloud-keys/admin admin@<IP_flottante_recette>
  hostname
  cloud-init status
  dpkg -l nginx postgresql vim git curl htop python3 | grep ^ii
  sudo -n true && echo "sudo OK"
  ```
  Attendu : `recette`, `status: done`, tous les paquets listés, `sudo OK`.
- [ ] Droits de `dev` (avec `-i ~/tp-cloud-keys/dev`) :
  - recette : `sudo -n true` fonctionne ;
  - preprod / prod : connexion OK, `sudo -n true` **échoue** ;
  - backup : connexion **refusée**.
- [ ] Accès à vm-backup **par rebond** (pas d'IP flottante), sans rien changer à la config SSH :
  ```bash
  ssh -i ~/tp-cloud-keys/admin \
      -o ProxyCommand="ssh -i $HOME/tp-cloud-keys/admin -W %h:%p admin@<IP_flottante_prod>" \
      admin@192.168.30.13
  ```
  `ProxyCommand` permet de donner la clé pour la VM de rebond, ce que l'option `-J` ne fait pas.
- [ ] Règles réseau : `ping` OK vers les 3 IP flottantes, port 5432 ouvert sur recette/preprod mais **fermé** sur prod (`nc -zv <ip> 5432`), et vm-backup joignable en SSH uniquement depuis les 3 VMs.
- [ ] Nommage : toutes les ressources sont en `<etudiant1>.<etudiant2>.<client>.<role>`.
- [ ] Lancer `./destroy.sh <client>` puis vérifier que **tout** a disparu.

- [ ] **Commit n°14** – À chaque bug corrigé (remplacer les <...>) :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add <fichiers corrigés>
  git commit -m "fix(<partie>): <ce qui est corrigé>"
  git push
  ```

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
- [ ] Après un push sur GitLab : **Build > Pipelines**, le job doit être vert.

- [ ] **Commit n°13** :
  ```bash
  shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
  git add .gitlab-ci.yml
  git commit -m "ci: add shellcheck pipeline"
  git push
  ```

## Étape 14 – README final et rendu (avant le 20/12/2026)

Le dépôt GitLab [`monteil-langard_tp-devops`](https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops) existe déjà, il est privé et contient nos deux noms.

- [ ] Vérifier dans **Manage > Members** : nous deux (Maintainer) et le formateur avec le rôle **Developer**, personne d'autre.
- [ ] Fusionner les branches dans `main` par merge request : **Code > Merge requests > New merge request**, branche source `monteil` (ou `langard`), cible `main`. L'autre relit, puis **Merge**.
- [ ] README final (critères notés) : **objectif**, **prérequis** (WSL/Linux, client OpenStack, openrc, clés SSH), **utilisation** (`./deploy.sh <client>`, `./destroy.sh <client>`, accès SSH par rebond), **répartition du travail**.
- [ ] Paragraphe **IA générative** si utilisée : outil(s), pour quoi faire, méthode de travail.
- [ ] Dernier push **au plus tard le 20 décembre 2026**, pipeline vert sur `main`.
- [ ] Préparer l'oral : chacun doit pouvoir expliquer **tout** le code.

## Plan de commits

### Comment commiter

Depuis le dossier du dépôt GitLab, à la fin d'une étape qui fonctionne :

```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git status
git add <fichiers de l'étape>
git commit -m "<titre>" -m "<explication>"
git push -u origin <votre-branche>
```

- Le **titre** (1er `-m`) : en anglais, à l'impératif, moins de 72 caractères, préfixé par le type (`feat`, `fix`, `chore`, `ci`, `docs`).
- L'**explication** (2e `-m`) : en anglais, ce qui a été fait et pourquoi.
- Ajouter **uniquement** les fichiers de l'étape (`git add <fichier>`), pas `git add .` à l'aveugle : vérifier avec `git status` qu'aucun `openrc` ni clé privée ne part.
- Après un `git push`, vérifier le pipeline dans **Build > Pipelines** (à partir du commit n°13).

### Quand et avec quel texte

| N° | Quand | Fichiers | Titre | Explication |
|---|---|---|---|---|
| 1 | Fin étape 2 | `.gitignore`, `.gitattributes`, `deploy.sh`, `destroy.sh`, `config/`, `lib/` | `chore: add project structure and git settings` | `Create the script skeleton, ignore OpenStack credentials and private keys, and force LF line endings for shell scripts.` |
| 2 | Fin étape 4 | `config/variables.sh` | `feat(config): add deployment variables` | `Declare image, flavors, fixed IPs, external network, DNS, packages and SSH public keys in a single file so scripts contain no hard-coded values.` |
| 3 | Étape 5 (log, erreurs, vérifs) | `lib/functions.sh` | `feat(lib): add logging and input validation functions` | `Add log_info, log_error, exit_with_error, check_client_name_argument and check_openstack_credentials to fail early with clear messages.` |
| 4 | Fin étape 5 | `lib/functions.sh` | `feat(lib): add resource naming and existence helpers` | `Build every resource name as <student1>.<student2>.<client>.<role> and check if a resource already exists so the deployment can be re-run safely.` |
| 5 | Fin étape 6 | `lib/functions.sh` | `feat(network): create network, subnet and router` | `Create the client network with subnet 192.168.30.0/24 and the school DNS, and a router with the iwan external gateway.` |
| 6 | Fin étape 7 | `lib/functions.sh` (+ `config/variables.sh` si ports ajoutés) | `feat(security): add least-privilege security groups` | `Create one security group per VM: web ports and ICMP from anywhere, PostgreSQL only on recette and preprod, SSH and ICMP on backup only from the three other VMs.` |
| 7 | Étape 8 (base) | `lib/functions.sh` | `feat(cloud-init): generate user-data for each VM` | `Generate cloud-init user-data with system upgrade, hostname from the role, common and role-specific packages, and ansible and admin users with passwordless sudo.` |
| 8 | Fin étape 8 | `lib/functions.sh` | `feat(cloud-init): set dev user permissions per environment` | `Give dev sudo on recette, a non-sudo account on preprod and prod, and no account on backup.` |
| 9 | Étape 9 (ports + VMs) | `lib/functions.sh` | `feat(compute): create ports with fixed IPs and servers` | `Create a port with the fixed IP and security group of each VM, then boot the server on that port with its cloud-init user-data.` |
| 10 | Fin étape 9 | `lib/functions.sh` | `feat(compute): attach floating IPs except on backup` | `Allocate a floating IP on iwan for recette, preprod and prod, tracked by its description, and print a deployment summary.` |
| 11 | Fin étape 10 | `deploy.sh` | `feat: add deploy script` | `Deploy the whole client infrastructure from the client name only, with strict mode and error handling.` |
| 12 | Fin étape 11 | `destroy.sh` (+ `lib/functions.sh`) | `feat: add destroy script` | `Delete every resource of a client in dependency order: floating IPs, servers, ports, router, subnet, network and security groups. Missing resources are skipped.` |
| 13 | Fin étape 13 | `.gitlab-ci.yml` | `ci: add shellcheck pipeline` | `Run shellcheck on every push using gitlab.com shared runners.` |
| 14 | Pendant l'étape 12, à chaque bug | fichiers corrigés | `fix(<partie>): <ce qui est corrigé>` | Ex. : `fix(security): restrict backup SSH to internal VMs` / `Backup was reachable from the whole subnet; allow only the three VM fixed IPs.` |
| 15 | Étape 14 | `README.md` | `docs: write README with goal, prerequisites and usage` | `Describe the project goal, required tools and credentials, how to run deploy and destroy, and how to reach the backup VM through a jump host.` |
| 16 | Étape 14 | `README.md` | `docs: add generative AI usage section` | `Explain which AI tools were used, for what, and how their output was checked.` |

### Commandes prêtes à copier (titre seul)

Remplacer `monteil` par `langard` pour ton collègue. Le `-u origin <branche>` n'est utile qu'au premier push ; ensuite `git push` suffit.
Si un fichier n'a pas changé (ex. `config/variables.sh` au commit n°6), Git l'ignore simplement.

**Commit n°1** – Fin étape 2
```bash
git add .gitignore .gitattributes deploy.sh destroy.sh config lib
git commit -m "chore: add project structure and git settings"
git push -u origin monteil
```

**Commit n°2** – Fin étape 4
```bash
git add config/variables.sh
git commit -m "feat(config): add deployment variables"
git push
```

**Commit n°3** – Étape 5 (log, erreurs, vérifs)
```bash
git add lib/functions.sh
git commit -m "feat(lib): add logging and input validation functions"
git push
```

**Commit n°4** – Fin étape 5
```bash
git add lib/functions.sh
git commit -m "feat(lib): add resource naming and existence helpers"
git push
```

**Commit n°5** – Fin étape 6
```bash
git add lib/functions.sh
git commit -m "feat(network): create network, subnet and router"
git push
```

**Commit n°6** – Fin étape 7
```bash
git add lib/functions.sh config/variables.sh
git commit -m "feat(security): add least-privilege security groups"
git push
```

**Commit n°7** – Étape 8 (base)
```bash
git add lib/functions.sh
git commit -m "feat(cloud-init): generate user-data for each VM"
git push
```

**Commit n°8** – Fin étape 8
```bash
git add lib/functions.sh
git commit -m "feat(cloud-init): set dev user permissions per environment"
git push
```

**Commit n°9** – Étape 9 (ports + VMs)
```bash
git add lib/functions.sh
git commit -m "feat(compute): create ports with fixed IPs and servers"
git push
```

**Commit n°10** – Fin étape 9
```bash
git add lib/functions.sh
git commit -m "feat(compute): attach floating IPs except on backup"
git push
```

**Commit n°11** – Fin étape 10
```bash
git add deploy.sh
git commit -m "feat: add deploy script"
git push
```

**Commit n°12** – Fin étape 11
```bash
git add destroy.sh lib/functions.sh
git commit -m "feat: add destroy script"
git push
```

**Commit n°13** – Fin étape 13
```bash
git add .gitlab-ci.yml
git commit -m "ci: add shellcheck pipeline"
git push
```

**Commit n°14** – Étape 12, à chaque bug
```bash
git add <fichiers corrigés>
git commit -m "fix(<partie>): <ce qui est corrigé>"
git push
```

**Commit n°15** – Étape 14
```bash
git add README.md
git commit -m "docs: write README with goal, prerequisites and usage"
git push
```

**Commit n°16** – Étape 14
```bash
git add README.md
git commit -m "docs: add generative AI usage section"
git push
```

Le commit n°13 (CI) peut être fait plus tôt, juste après le n°1, pour profiter de Shellcheck à chaque push.
Il n'y a pas d'obligation de suivre ces numéros à la lettre : l'important est un commit par étape fonctionnelle, avec un message clair.
