# Procédure complète, étape par étape — version Tancrède (branche `langard`)

Cette procédure explique **tout** le TP, dans l'ordre, avec **toutes les commandes** à taper, y compris les commits.
Chacun de nous deux la suit du début à la fin sur sa propre branche (`monteil` ou `langard`).

**Comment l'utiliser**
- Les blocs `bash` se copient-collent **tels quels** dans le terminal WSL, dans l'ordre (clic droit ou `Ctrl+Shift+V` pour coller).
- Les blocs qui commencent par `cat > fichier <<'EOF'` **créent** un fichier ; ceux en `cat >> fichier <<'EOF'` **ajoutent** à la fin d'un fichier. Les deux s'arrêtent à la ligne `EOF`.
- Avant chaque commit, on lance Shellcheck : **il ne doit rien afficher**.
- À l'oral, il faut savoir expliquer chaque ligne : lis les explications et relis le code avant de committer.

**Règles de code demandées par le formateur**
- Scripts **entièrement en anglais** (fichiers, variables, fonctions, messages).
- **Fonctions au nom explicite** : `create_router`, `attach_floating_ip`, `delete_security_groups`…
- **Pas de commentaire inutile** qui répète le code. Le seul commentaire gardé explique un *pourquoi* (étape 9).
- **On ne touche pas à la configuration SSH de l'utilisateur** : ni `~/.ssh/config`, ni les clés de `~/.ssh`, ni l'agent SSH. Les clés du TP sont dans `~/tp-cloud-keys/` et les options sont passées à `ssh` en ligne de commande.

**Deux dépôts**

| Dépôt | Usage |
|---|---|
| GitLab [`BaptisteMonteil/monteil-langard_tp-devops`](https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops) (privé : nous deux + le formateur) | **Le rendu** : tout le code. |
| GitHub `sae5.02-piloter-un-projet-informatique` | Nos notes : sujet, cette procédure, suivi. Aucun code. |

> **Tancrède, à lire avant de commencer.**
> Baptiste a déjà poussé le code complet sur `main`, dans un seul fichier `lib/functions.sh`. **Ta mission : découper ce fichier en fichiers thématiques** (section « Ta mission » ci-dessous), avec tes propres commits sur ta branche `langard`, puis une merge request vers `main`.
> Pour le reste de cette procédure :
> 1. Étapes 0 à 3 : à faire **en entier avant le découpage** (outils, ton accès OpenStack, ton jeton GitLab, tes clés SSH).
> 2. Étapes 4 à 13 : **ne recolle pas** les blocs `cat > ... <<'EOF'` (tu écraserais le code). Lis le code et les explications, retrouve-le dans le fichier indiqué ci-dessous, et lance les tests avec ton openrc et le client `test-langard`.
>
> Où se trouve le code de chaque étape après ton découpage :
>
> | Étape | Fichier |
> |---|---|
> | 4, 6, 7, 8.1 (variables) | `config/variables.sh` |
> | 5 (logs, vérifications, noms, recherches) | `lib/common.sh` |
> | 6 et 7 (réseau, routeur, groupes de sécurité) | `lib/network.sh` |
> | 8.2 (cloud-init) | `lib/cloud_init.sh` |
> | 9 (ports, VMs, IP flottantes, récapitulatif) | `lib/servers.sh` |
> | 12 (suppressions) | `lib/cleanup.sh` |

## Ta mission : découper `lib/functions.sh`

Le résultat attendu est visible dans [`apercu-decoupage/`](../apercu-decoupage) : mêmes fonctions, rangées en 5 fichiers, et `destroy.sh` ne charge que ce dont il a besoin. Aucune fonction n'est modifiée.

### M1 – Cloner et créer ta branche

Prérequis : Baptiste t'a ajouté comme membre du dépôt GitLab, et tu as fait les étapes 0 à 3 (dont ton jeton GitLab, étape 2.1).
```bash
git config --global user.name "Tancrède Langard"
git config --global user.email "ton-adresse@exemple.fr"
git config --global core.autocrlf input
git config --global credential.helper store
cd ~
git clone https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops.git
cd monteil-langard_tp-devops
git switch -c langard
git push -u origin langard
git clone https://github.com/BaptisteMonteil/sae5.02-piloter-un-projet-informatique.git ~/notes-tp
```
Identifiant : ton nom d'utilisateur GitLab (`tancredelangard`, pas le nom affiché) ; mot de passe : ton jeton `glpat-...` créé depuis ce même compte.

Si le dépôt est déjà cloné et la branche `langard` déjà créée (cas du 16/12), ne relance ni les `git clone` ni `git switch -c` :
```bash
git config --global core.autocrlf input
cd ~/monteil-langard_tp-devops
git switch langard
git pull
git -C ~/notes-tp pull
git rev-list --left-right --count main...langard
```
Le compteur doit afficher `0 0` : `langard` part bien du `main` à jour.

**Validation :** `git branch` affiche `* langard`, et `ls lib` affiche `cloud_init.sh` et `functions.sh`.

### M2 – Vérifier que tout marche avant de toucher au code
```bash
source ~/openstack/<ton-fichier-openrc>.sh
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
./deploy.sh test-langard
./destroy.sh test-langard
```
**Validation :** Shellcheck muet, déploiement et suppression sans erreur. Comme ça, si un problème apparaît après le découpage, on sait qu'il vient du découpage.

### M3 – Commit 1 : regrouper les variables par thème

On garde les clés SSH déjà présentes dans le dépôt.
```bash
grep '_SSH_PUBLIC_KEY=' config/variables.sh > /tmp/repo-ssh-keys
grep -v '_SSH_PUBLIC_KEY=' ~/notes-tp/apercu-decoupage/config/variables.sh > config/variables.sh
cat /tmp/repo-ssh-keys >> config/variables.sh
git diff --stat
tail -4 config/variables.sh
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
```
**Validation :** `tail` affiche une ligne vide puis les 3 clés ; Shellcheck muet.
```bash
git add config/variables.sh
git commit -m "refactor(config): group variables by topic"
git push
```

### M4 – Commit 2 : fonctions communes

```bash
cp ~/notes-tp/apercu-decoupage/lib/common.sh lib/
grep -c "^[a-z_]*() {" lib/common.sh
```
**Validation :** `12`. Pas encore de test : `deploy.sh` charge toujours `functions.sh`, qui contient les mêmes fonctions.
```bash
git add lib/common.sh
git commit -m "refactor(lib): move logging, checks and naming helpers to common.sh"
git push
```

### M5 – Commit 3 : réseau et sécurité
```bash
cp ~/notes-tp/apercu-decoupage/lib/network.sh lib/
grep -c "^[a-z_]*() {" lib/network.sh
git add lib/network.sh
git commit -m "refactor(lib): move network and security group functions to network.sh"
git push
```
**Validation :** `8`.

### M6 – Commit 4 : serveurs
```bash
cp ~/notes-tp/apercu-decoupage/lib/servers.sh lib/
grep -c "^[a-z_]*() {" lib/servers.sh
git add lib/servers.sh
git commit -m "refactor(lib): move port, server and floating IP functions to servers.sh"
git push
```
**Validation :** `5`.

### M7 – Commit 5 : suppressions
```bash
cp ~/notes-tp/apercu-decoupage/lib/cleanup.sh lib/
grep -c "^[a-z_]*() {" lib/cleanup.sh
git add lib/cleanup.sh
git commit -m "refactor(lib): move deletion functions to cleanup.sh"
git push
```
**Validation :** `6`.

### M8 – Commit 6 : brancher les scripts sur les nouveaux fichiers et supprimer `functions.sh`
```bash
cp ~/notes-tp/apercu-decoupage/deploy.sh ~/notes-tp/apercu-decoupage/destroy.sh .
cp ~/notes-tp/apercu-decoupage/lib/cloud_init.sh lib/
git rm -q lib/functions.sh
ls lib
grep -c "^[a-z_]*() {" lib/*.sh
grep "source" deploy.sh destroy.sh
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
./deploy.sh test-langard
./deploy.sh test-langard
./destroy.sh test-langard
```
**Validation :**
- `ls lib` : `cleanup.sh cloud_init.sh common.sh network.sh servers.sh` ;
- fonctions : cleanup 6, cloud_init 4, common 12, network 8, servers 5 (35 au total) ;
- `deploy.sh` charge common, network, cloud_init, servers ; `destroy.sh` charge common et cleanup ;
- Shellcheck muet ; 1er déploiement OK, 2e uniquement des « already exists », suppression sans erreur.
```bash
git add deploy.sh destroy.sh lib
git commit -m "refactor: load thematic library files and remove functions.sh"
git push
```

### M9 – Merge request vers `main`

1. Sur GitLab : **Code > Merge requests > New merge request**, source `langard`, cible `main`, **Compare branches and continue**.
2. Titre : `Split functions.sh into thematic library files`. Description :
   `Move the 35 functions of lib/functions.sh into common.sh, network.sh, cloud_init.sh, servers.sh and cleanup.sh without changing them. destroy.sh now loads only common.sh and cleanup.sh. Tested with deploy and destroy on client test-langard.`
3. Assigner Baptiste en **Reviewer**, puis **Create merge request**.
4. Vérifier que le pipeline Shellcheck de la merge request est **vert**.
5. Baptiste relit et clique **Merge**.

Ensuite, pour rester à jour :
```bash
git switch main
git pull
git switch langard
git merge --no-edit main
```

## Sommaire

0. [Ouvrir WSL et installer les outils](#étape-0--ouvrir-wsl-et-installer-les-outils)
1. [Accès à OpenStack](#étape-1--accès-à-openstack)
2. [Jeton GitLab, clonage et arborescence](#étape-2--jeton-gitlab-clonage-et-arborescence) — commit 1
3. [Clés SSH du TP](#étape-3--clés-ssh-du-tp)
4. [Fichier de variables](#étape-4--fichier-de-variables) — commit 2
5. [Fonctions de base](#étape-5--fonctions-de-base) — commits 3 et 4
6. [Réseau, sous-réseau, routeur](#étape-6--réseau-sous-réseau-routeur) — commit 5
7. [Groupes de sécurité](#étape-7--groupes-de-sécurité) — commit 6
8. [cloud-init](#étape-8--cloud-init) — commits 7 et 8
9. [Ports, VMs et IP flottantes](#étape-9--ports-vms-et-ip-flottantes) — commits 9 et 10
10. [Script deploy.sh et premier déploiement](#étape-10--script-deploysh-et-premier-déploiement) — commit 11
11. [Vérifications](#étape-11--vérifications) — commits 14 si correction
12. [Script destroy.sh](#étape-12--script-destroysh) — commit 12
13. [Pipeline GitLab CI](#étape-13--pipeline-gitlab-ci) — commit 13
14. [README et rendu](#étape-14--readme-et-rendu-avant-le-20122026) — commits 15 et 16
15. [Récapitulatif des commits](#récapitulatif-des-commits)

---

## Étape 0 – Ouvrir WSL et installer les outils

**Pourquoi :** les scripts sont en Bash, on travaille donc dans WSL (Linux dans Windows), déjà installé sur nos machines.

Ouvrir WSL : touche Windows, taper `wsl`, Entrée. Ou depuis PowerShell :
```powershell
wsl ~
```

Installer les outils (le client OpenStack depuis `apt`, comme le demande le sujet) et configurer Git **avec son propre nom**, car l'historique est noté :
```bash
sudo apt update
sudo apt install -y python3-openstackclient shellcheck git openssh-client netcat-openbsd
openstack --version
shellcheck --version
git config --global user.name "Prénom Nom"
git config --global user.email "adresse@exemple.fr"
git config --global core.autocrlf input
```
`core.autocrlf input` empêche Git d'ajouter des fins de ligne Windows (`\r`) qui cassent les scripts Bash.

Pour éditer les fichiers : `code .` dans un dossier ouvre VS Code connecté à WSL.

## Étape 1 – Accès à OpenStack

**Pourquoi :** les scripts parlent à OpenStack avec un **identifiant d'application** (plus sûr que son mot de passe), chargé par un fichier `openrc`.

1. Interface web OpenStack de l'IUT > **Identité > Identifiants d'application** > **Créer** : rôle **`member`**, secret **sans caractères spéciaux**, expiration après le 20/12.
2. Télécharger le fichier **openrc**, puis le copier dans WSL **hors du dépôt** :
```bash
mkdir -p ~/openstack
cp /mnt/c/Users/$(cmd.exe /c 'echo %USERNAME%' 2>/dev/null | tr -d '\r')/Downloads/*openrc*.sh ~/openstack/
ls ~/openstack
```
3. À faire **dans chaque nouveau terminal** avant de lancer les scripts :
```bash
source ~/openstack/*openrc*.sh
openstack token issue
openstack image list | grep debian-13
openstack flavor list
openstack network show 6f25282c-0ad5-4f3d-bba0-563d09c7f6b8 -c name
```
`token issue` doit afficher un jeton, l'image `debian-13-generic-cloud-v2026.02` et les flavors `m1.nano` / `m1.micro` doivent apparaître, et le réseau doit s'appeler `iwan`.

⚠️ Le fichier `openrc` contient le secret : il ne va **jamais** dans le dépôt.

## Étape 2 – Jeton GitLab, clonage et arborescence

### 2.1 Créer son jeton GitLab (chacun le sien)

**Pourquoi :** on pousse en HTTPS avec un jeton plutôt qu'en SSH, pour ne pas toucher à sa config SSH.

1. gitlab.com > avatar > **Edit profile** > **Access > Personal access tokens** (<https://gitlab.com/-/user_settings/personal_access_tokens>).
2. Flèche de **Generate token** > **Legacy token**.
3. Token name `tp-devops-wsl`, expiration `2026-12-31`, scopes **`read_repository`** et **`write_repository`** uniquement.
4. Valider et **copier tout de suite** le jeton `glpat-...` (affiché une seule fois).

### 2.2 Cloner le dépôt et créer sa branche

```bash
git config --global credential.helper store
cd ~
git clone https://gitlab.com/BaptisteMonteil/monteil-langard_tp-devops.git
cd monteil-langard_tp-devops
git switch -c langard
```
Username : votre identifiant GitLab. Password : le jeton (rien ne s'affiche en le collant, c'est normal). `credential.helper store` le mémorise pour les prochains `push`.

**Pourquoi une branche chacun :** chacun construit toute l'infra de son côté, sans écraser le travail de l'autre. On fusionne dans `main` à la fin (étape 14).

### 2.3 Arborescence

**Pourquoi :** le sujet demande de séparer les variables et les fonctions des scripts principaux. Chaque fichier commence par un *shebang* (`#!/usr/bin/env bash`), sinon Shellcheck renvoie l'erreur SC2148.

```bash
mkdir -p config lib
for script in deploy.sh destroy.sh config/variables.sh lib/functions.sh; do
    printf '#!/usr/bin/env bash\n' > "$script"
done
chmod +x deploy.sh destroy.sh
printf '%s\n' '*openrc*' 'clouds.yaml' '*.pem' '*.key' 'id_*' > .gitignore
printf '%s\n' '*.sh text eol=lf' '*.yml text eol=lf' '*.yaml text eol=lf' > .gitattributes
```
`.gitignore` empêche de committer par erreur l'openrc ou une clé privée ; `.gitattributes` force les fins de ligne Linux.

**Commit n°1 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add .gitignore .gitattributes deploy.sh destroy.sh config lib
git commit -m "chore: add project structure and git settings"
git push -u origin langard
```

## Étape 3 – Clés SSH du TP

**Pourquoi :** le sujet interdit que les scripts génèrent des clés. On les crée **une fois à la main**, une par utilisateur, dans un dossier à part (pas dans `~/.ssh`), et seules les **clés publiques** iront dans le fichier de variables.

```bash
mkdir -p ~/tp-cloud-keys
chmod 700 ~/tp-cloud-keys
ssh-keygen -t ed25519 -N "" -f ~/tp-cloud-keys/ansible -C "ansible"
ssh-keygen -t ed25519 -N "" -f ~/tp-cloud-keys/admin -C "admin"
ssh-keygen -t ed25519 -N "" -f ~/tp-cloud-keys/dev -C "dev"
cat ~/tp-cloud-keys/*.pub
```
Pas de commit : ces fichiers sont hors du dépôt.

## Étape 4 – Fichier de variables

**Pourquoi :** aucune valeur ne doit être écrite en dur dans les scripts. Tout ce qui peut changer (noms, IPs, image, flavors, clés) est ici.

Remplacer les trois clés par les lignes affichées par `cat ~/tp-cloud-keys/*.pub` avant de lancer ce bloc (ou après, dans VS Code) :
```bash
cat > config/variables.sh <<'EOF'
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

ANSIBLE_SSH_PUBLIC_KEY="ssh-ed25519 AAAA...remplacer... ansible"
ADMIN_SSH_PUBLIC_KEY="ssh-ed25519 AAAA...remplacer... admin"
DEV_SSH_PUBLIC_KEY="ssh-ed25519 AAAA...remplacer... dev"
EOF
```

**Explications**
- `# shellcheck disable=SC2034` : sans cette ligne, Shellcheck signale chaque variable comme « inutilisée », car elles ne servent que dans les scripts qui chargent ce fichier avec `source`.
- `declare -A` crée un **tableau associatif** : `${VM_FLAVOR[vm-prod]}` vaut `m1.micro`. Ça évite d'écrire un `if` par VM.
- `VM_ROLES` donne l'ordre de création des VMs.

**Commit n°2 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add config/variables.sh
git commit -m "feat(config): add deployment variables"
git push
```

## Étape 5 – Fonctions de base

**Pourquoi :** des petites fonctions réutilisables pour afficher des messages, arrêter proprement en cas d'erreur et vérifier les prérequis **avant** de créer quoi que ce soit.

### 5.1 Messages et vérifications

```bash
cat > lib/functions.sh <<'EOF'
#!/usr/bin/env bash

log_info() {
    printf '[%s] INFO  %s\n' "$(date '+%H:%M:%S')" "$*"
}

log_error() {
    printf '[%s] ERROR %s\n' "$(date '+%H:%M:%S')" "$*" >&2
}

exit_with_error() {
    log_error "$*"
    exit 1
}

check_client_name_argument() {
    if [[ $# -ne 1 ]]; then
        exit_with_error "Usage: $0 <client_name>"
    fi
    if [[ ! $1 =~ ^[a-z0-9-]+$ ]]; then
        exit_with_error "Invalid client name '$1': use lowercase letters, digits and hyphens only."
    fi
}

check_openstack_credentials() {
    if ! command -v openstack >/dev/null 2>&1; then
        exit_with_error "OpenStack CLI not found. Install it with: sudo apt install python3-openstackclient"
    fi
    if ! openstack token issue >/dev/null 2>&1; then
        exit_with_error "OpenStack authentication failed. Load your credentials first: source <openrc-file>"
    fi
}
EOF
```

**Explications**
- `log_error` écrit sur la sortie d'erreur (`>&2`), séparée des messages normaux.
- `exit_with_error` affiche l'erreur puis quitte avec le code 1 : le script s'arrête avec un message clair.
- `check_client_name_argument` vérifie qu'il y a **un seul** paramètre, composé de minuscules, chiffres et tirets (le nom sert dans tous les noms de ressources).
- `check_openstack_credentials` vérifie que le client OpenStack est installé et que l'`openrc` a été chargé.

**Commit n°3 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "feat(lib): add logging and input validation functions"
git push
```

### 5.2 Nommage et existence des ressources

```bash
cat >> lib/functions.sh <<'EOF'

build_resource_name() {
    local role="$1"
    echo "${STUDENT1_NAME}.${STUDENT2_NAME}.${CLIENT_NAME}.${role}"
}

resource_exists() {
    local resource_name="$1"
    shift
    openstack "$@" show "$resource_name" >/dev/null 2>&1
}

delete_resource_if_exists() {
    local resource_name="$1"
    shift
    if resource_exists "$resource_name" "$@"; then
        log_info "Deleting $* ${resource_name}"
        openstack "$@" delete "$resource_name"
    fi
}
EOF
```

**Explications**
- `build_resource_name vm-prod` renvoie `monteil.langard.<client>.vm-prod` : le nommage du sujet est garanti partout.
- `resource_exists <nom> <type>` lance `openstack <type> show <nom>` en silence et renvoie vrai si la ressource existe. Le type peut faire deux mots (`security group`), d'où `shift` puis `"$@"`.
- Grâce à ces tests, on peut **relancer** les scripts sans erreur : ce qui existe déjà est ignoré (idempotence).
- `delete_resource_if_exists` servira au script de suppression.

**Commit n°4 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "feat(lib): add resource naming and existence helpers"
git push
```

## Étape 6 – Réseau, sous-réseau, routeur

**Pourquoi :** les VMs ont besoin d'un réseau privé 192.168.30.0/24, et d'un routeur vers `iwan` pour sortir sur Internet et recevoir des IP flottantes.

```bash
cat >> config/variables.sh <<'EOF'

SUBNET_ALLOCATION_POOL="start=192.168.30.100,end=192.168.30.200"
EOF

cat >> lib/functions.sh <<'EOF'

create_network() {
    local network_name
    network_name="$(build_resource_name network)"
    if resource_exists "$network_name" network; then
        log_info "Network ${network_name} already exists"
        return 0
    fi
    log_info "Creating network ${network_name}"
    openstack network create "$network_name" >/dev/null
}

create_subnet() {
    local subnet_name
    subnet_name="$(build_resource_name subnet)"
    if resource_exists "$subnet_name" subnet; then
        log_info "Subnet ${subnet_name} already exists"
        return 0
    fi
    log_info "Creating subnet ${subnet_name} (${SUBNET_CIDR})"
    openstack subnet create "$subnet_name" \
        --network "$(build_resource_name network)" \
        --subnet-range "$SUBNET_CIDR" \
        --allocation-pool "$SUBNET_ALLOCATION_POOL" \
        --dns-nameserver "$DNS_SERVER" >/dev/null
}

create_router() {
    local router_name
    router_name="$(build_resource_name router)"
    if resource_exists "$router_name" router; then
        log_info "Router ${router_name} already exists"
        return 0
    fi
    log_info "Creating router ${router_name}"
    openstack router create "$router_name" >/dev/null
    openstack router set "$router_name" --external-gateway "$EXTERNAL_NETWORK_ID"
    openstack router add subnet "$router_name" "$(build_resource_name subnet)"
}
EOF
```

**Explications**
- `--allocation-pool` limite les adresses distribuées automatiquement (DHCP, routeur) à .100–.200. Sans ça, OpenStack pourrait donner .10 à un port interne **avant** qu'on crée la VM recette, et la création échouerait.
- `--dns-nameserver` donne le DNS de l'IUT aux VMs (sinon `apt` ne trouve pas les dépôts).
- `router set --external-gateway` relie le routeur à `iwan` ; `router add subnet` le relie à notre sous-réseau.

**Test à la main** (avec un nom de client de test) :
```bash
source ~/openstack/*openrc*.sh
bash -c 'source config/variables.sh; for f in lib/*.sh; do source "$f"; done; CLIENT_NAME=test-langard; create_network; create_subnet; create_router'
openstack router show monteil.langard.test-langard.router -c external_gateway_info -c interfaces_info
```
On supprimera ces ressources de test avec `destroy.sh` à l'étape 12 (ou relancer : rien n'est recréé en double).

**Commit n°5 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add config/variables.sh lib/functions.sh
git commit -m "feat(network): create network, subnet and router"
git push
```

## Étape 7 – Groupes de sécurité

**Pourquoi :** principe du moindre privilège : chaque VM n'ouvre que ce dont elle a besoin.

| Groupe | Entrant autorisé | Depuis |
|---|---|---|
| `sg-recette`, `sg-preprod` | TCP 22, 80, 443, 5432 + ICMP | partout (`0.0.0.0/0`) |
| `sg-prod` | TCP 22, 80, 443 + ICMP | partout |
| `sg-backup` | TCP 22 + ICMP | 192.168.30.10, .11, .12 uniquement |

```bash
cat >> config/variables.sh <<'EOF'

PUBLIC_SOURCE_CIDR="0.0.0.0/0"
declare -A VM_ALLOWED_TCP_PORTS=( [vm-recette]="22 80 443 5432" [vm-preprod]="22 80 443 5432" [vm-prod]="22 80 443" [vm-backup]="22" )
EOF

cat >> lib/functions.sh <<'EOF'

build_security_group_name() {
    local role="$1"
    build_resource_name "sg-${role#vm-}"
}

list_allowed_source_cidrs() {
    local role="$1"
    local other_role
    if [[ "${VM_HAS_FLOATING_IP[$role]}" == "true" ]]; then
        echo "$PUBLIC_SOURCE_CIDR"
        return 0
    fi
    for other_role in "${VM_ROLES[@]}"; do
        if [[ "$other_role" != "$role" ]]; then
            echo "${VM_FIXED_IP[$other_role]}/32"
        fi
    done
}

allow_ingress_tcp_port() {
    local security_group="$1"
    local port="$2"
    local source_cidr="$3"
    openstack security group rule create "$security_group" \
        --ingress --ethertype IPv4 --protocol tcp \
        --dst-port "$port" --remote-ip "$source_cidr" >/dev/null
}

allow_ingress_icmp() {
    local security_group="$1"
    local source_cidr="$2"
    openstack security group rule create "$security_group" \
        --ingress --ethertype IPv4 --protocol icmp \
        --remote-ip "$source_cidr" >/dev/null
}

create_security_group() {
    local role="$1"
    local security_group source_cidr port
    local -a allowed_ports
    security_group="$(build_security_group_name "$role")"
    if resource_exists "$security_group" security group; then
        log_info "Security group ${security_group} already exists"
        return 0
    fi
    log_info "Creating security group ${security_group}"
    openstack security group create "$security_group" >/dev/null
    read -ra allowed_ports <<< "${VM_ALLOWED_TCP_PORTS[$role]}"
    while read -r source_cidr; do
        for port in "${allowed_ports[@]}"; do
            allow_ingress_tcp_port "$security_group" "$port" "$source_cidr"
        done
        allow_ingress_icmp "$security_group" "$source_cidr"
    done < <(list_allowed_source_cidrs "$role")
}

create_security_groups() {
    local role
    for role in "${VM_ROLES[@]}"; do
        create_security_group "$role"
    done
}
EOF
```

**Explications**
- Les ports autorisés par VM sont dans `VM_ALLOWED_TCP_PORTS` : pour ouvrir un port, on modifie la variable, pas le code.
- `list_allowed_source_cidrs` : une VM **avec** IP flottante est publique (`0.0.0.0/0`) ; la VM **sans** IP flottante (backup) n'accepte que les IP fixes des autres VMs (`/32` = une seule adresse).
- `read -ra` transforme `"22 80 443"` en tableau pour la boucle.
- Le trafic sortant est autorisé automatiquement par OpenStack à la création du groupe.
- On n'attache **pas** le groupe `default` aux VMs (il est trop permissif) : à l'étape 9, chaque port reçoit uniquement son groupe.

**Commit n°6 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add config/variables.sh lib/functions.sh
git commit -m "feat(security): add least-privilege security groups"
git push
```

## Étape 8 – cloud-init

**Pourquoi :** cloud-init configure chaque VM à son premier démarrage : mise à jour, nom d'hôte, paquets, utilisateurs, clés SSH et sudo. Le script génère un fichier `user-data` par VM à partir des variables.

### 8.1 Variables cloud-init

```bash
sed -i '/^WEB_SERVER_PACKAGES=/d; /^BACKUP_SERVER_PACKAGES=/d' config/variables.sh

cat >> config/variables.sh <<'EOF'

declare -A VM_ROLE_PACKAGES=( [vm-recette]="nginx postgresql" [vm-preprod]="nginx postgresql" [vm-prod]="nginx postgresql" [vm-backup]="rsync" )
PASSWORDLESS_SUDO_RULE="ALL=(ALL) NOPASSWD:ALL"
declare -A DEV_USER_ACCESS=( [vm-recette]="sudo" [vm-preprod]="no-sudo" [vm-prod]="no-sudo" [vm-backup]="none" )
EOF
```

**Explications**
- Le `sed` supprime les deux anciennes listes de paquets, remplacées par `VM_ROLE_PACKAGES` (paquets par VM).
- `DEV_USER_ACCESS` décrit les droits de `dev` : `sudo` (recette), `no-sudo` (preprod, prod), `none` (backup : pas de compte, donc aucun accès).

**Commit n°7 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add config/variables.sh
git commit -m "feat(config): add cloud-init packages and user access settings"
git push
```

### 8.2 Génération du user-data

```bash
cat >> lib/functions.sh <<'EOF'

build_package_list() {
    local role="$1"
    local package
    local -a role_packages
    read -ra role_packages <<< "${VM_ROLE_PACKAGES[$role]}"
    for package in "${COMMON_PACKAGES[@]}" "${role_packages[@]}"; do
        echo "  - ${package}"
    done
}

build_user_entry() {
    local user_name="$1"
    local public_key="$2"
    local sudo_rule="$3"
    echo "  - name: ${user_name}"
    echo "    shell: /bin/bash"
    echo "    lock_passwd: true"
    if [[ -n "$sudo_rule" ]]; then
        echo "    sudo: \"${sudo_rule}\""
    fi
    echo "    ssh_authorized_keys:"
    echo "      - ${public_key}"
}

build_dev_user_entry() {
    local role="$1"
    case "${DEV_USER_ACCESS[$role]}" in
        sudo)
            build_user_entry dev "$DEV_SSH_PUBLIC_KEY" "$PASSWORDLESS_SUDO_RULE"
            ;;
        no-sudo)
            build_user_entry dev "$DEV_SSH_PUBLIC_KEY" ""
            ;;
        none)
            ;;
        *)
            exit_with_error "Unknown dev access '${DEV_USER_ACCESS[$role]}' for ${role}"
            ;;
    esac
}

generate_cloud_init_user_data() {
    local role="$1"
    local output_file="$2"
    {
        echo "#cloud-config"
        echo "hostname: ${role#vm-}"
        echo "manage_etc_hosts: true"
        echo "package_update: true"
        echo "package_upgrade: true"
        echo "packages:"
        build_package_list "$role"
        echo "users:"
        build_user_entry ansible "$ANSIBLE_SSH_PUBLIC_KEY" "$PASSWORDLESS_SUDO_RULE"
        build_user_entry admin "$ADMIN_SSH_PUBLIC_KEY" "$PASSWORDLESS_SUDO_RULE"
        build_dev_user_entry "$role"
    } > "$output_file"
}
EOF
```

**Explications**
- `hostname: ${role#vm-}` : `${role#vm-}` retire le préfixe, `vm-prod` donne `prod`.
- `manage_etc_hosts: true` ajoute le nom d'hôte dans `/etc/hosts` (évite l'avertissement « sudo: unable to resolve host »).
- `package_update` + `package_upgrade` : mise à jour au premier démarrage.
- `sudo: "ALL=(ALL) NOPASSWD:ALL"` : sudo sans mot de passe. Sans cette ligne, l'utilisateur n'a pas sudo.
- `lock_passwd: true` : pas de connexion par mot de passe, seulement par clé.
- La liste `users` ne contient pas `default` : l'utilisateur par défaut de l'image n'est pas créé, seuls nos trois utilisateurs existent.

**Test à la main** (affiche le fichier généré pour prod, sans rien créer) :
```bash
bash -c 'source config/variables.sh; for f in lib/*.sh; do source "$f"; done; generate_cloud_init_user_data vm-prod /tmp/user-data-prod.yaml'
cat /tmp/user-data-prod.yaml
```
Vérifier : `hostname: prod`, `nginx` et `postgresql` dans les paquets, `dev` présent **sans** ligne `sudo`.

**Commit n°8 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "feat(cloud-init): generate user-data for each VM"
git push
```

## Étape 9 – Ports, VMs et IP flottantes

**Pourquoi :** pour imposer l'IP fixe et le groupe de sécurité, on crée d'abord un **port** réseau, puis la VM branchée dessus. Ensuite, les trois VMs publiques reçoivent une IP flottante sur `iwan`.

### 9.1 Ports et serveurs

```bash
cat >> lib/functions.sh <<'EOF'

build_port_name() {
    local role="$1"
    build_resource_name "port-${role#vm-}"
}

create_port_with_fixed_ip() {
    local role="$1"
    local port_name
    port_name="$(build_port_name "$role")"
    if resource_exists "$port_name" port; then
        log_info "Port ${port_name} already exists"
        return 0
    fi
    log_info "Creating port ${port_name} (${VM_FIXED_IP[$role]})"
    openstack port create "$port_name" \
        --network "$(build_resource_name network)" \
        --fixed-ip subnet="$(build_resource_name subnet)",ip-address="${VM_FIXED_IP[$role]}" \
        --security-group "$(build_security_group_name "$role")" >/dev/null
}

create_server() {
    local role="$1"
    local server_name port_id user_data_file
    server_name="$(build_resource_name "$role")"
    if resource_exists "$server_name" server; then
        log_info "Server ${server_name} already exists"
        return 0
    fi
    port_id="$(openstack port show "$(build_port_name "$role")" -f value -c id)"
    user_data_file="$(mktemp)"
    generate_cloud_init_user_data "$role" "$user_data_file"
    log_info "Creating server ${server_name} (this takes about one minute)"
    openstack server create "$server_name" \
        --image "$IMAGE_NAME" \
        --flavor "${VM_FLAVOR[$role]}" \
        --port "$port_id" \
        --user-data "$user_data_file" \
        --wait >/dev/null
    rm -f "$user_data_file"
}
EOF
```

**Explications**
- `--fixed-ip subnet=...,ip-address=...` impose l'IP du schéma ; `--security-group` n'attache que notre groupe.
- `mktemp` crée un fichier temporaire pour le user-data, supprimé après la création.
- `--wait` attend que la VM soit `ACTIVE` avant de continuer.

**Commit n°9 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "feat(compute): create ports with fixed IPs and servers"
git push
```

### 9.2 IP flottantes et récapitulatif

```bash
cat >> lib/functions.sh <<'EOF'

build_floating_ip_description() {
    local role="$1"
    build_resource_name "fip-${role#vm-}"
}

find_floating_ip_address() {
    local description="$1"
    openstack floating ip list --long -f value -c "Floating IP Address" -c Description \
        | awk -v description="$description" '$2 == description { print $1 }'
}

attach_floating_ip() {
    local role="$1"
    local server_name description floating_ip
    if [[ "${VM_HAS_FLOATING_IP[$role]}" != "true" ]]; then
        return 0
    fi
    server_name="$(build_resource_name "$role")"
    description="$(build_floating_ip_description "$role")"
    floating_ip="$(find_floating_ip_address "$description")"
    if [[ -n "$floating_ip" ]]; then
        log_info "Floating IP ${floating_ip} already exists for ${server_name}"
        return 0
    fi
    # Floating IPs cannot be named, so they are tracked by their description.
    floating_ip="$(openstack floating ip create "$EXTERNAL_NETWORK_ID" \
        --description "$description" -f value -c floating_ip_address)"
    openstack server add floating ip "$server_name" "$floating_ip"
    log_info "Floating IP ${floating_ip} attached to ${server_name}"
}

create_virtual_machine() {
    local role="$1"
    create_port_with_fixed_ip "$role"
    create_server "$role"
    attach_floating_ip "$role"
}

print_deployment_summary() {
    local role floating_ip
    log_info "Deployment summary for client ${CLIENT_NAME}:"
    for role in "${VM_ROLES[@]}"; do
        floating_ip="none"
        if [[ "${VM_HAS_FLOATING_IP[$role]}" == "true" ]]; then
            floating_ip="$(find_floating_ip_address "$(build_floating_ip_description "$role")")"
        fi
        printf '    %-45s %-15s %s\n' "$(build_resource_name "$role")" "${VM_FIXED_IP[$role]}" "$floating_ip"
    done
}
EOF
```

**Explications**
- Une IP flottante n'a pas de nom : on la retrouve grâce à sa **description** (`monteil.langard.<client>.fip-prod`). C'est le seul commentaire du code, car ce *pourquoi* ne se devine pas.
- `find_floating_ip_address` liste les IP flottantes et garde celle dont la description correspond (`awk`).
- `create_virtual_machine` enchaîne port, serveur, IP flottante pour une VM.
- `print_deployment_summary` affiche nom, IP fixe et IP flottante de chaque VM.

**Commit n°10 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "feat(compute): attach floating IPs and print a deployment summary"
git push
```

## Étape 10 – Script deploy.sh et premier déploiement

**Pourquoi :** le script principal charge les variables et les fonctions, puis appelle les étapes dans l'ordre. Il se lit comme une liste d'actions.

```bash
cat > deploy.sh <<'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config/variables.sh
source "${SCRIPT_DIR}/config/variables.sh"
# shellcheck source=lib/functions.sh
source "${SCRIPT_DIR}/lib/functions.sh"

trap 'log_error "Deployment failed. Run ./destroy.sh ${CLIENT_NAME:-<client_name>} to clean up."' ERR

main() {
    check_client_name_argument "$@"
    CLIENT_NAME="$1"
    check_openstack_credentials

    create_network
    create_subnet
    create_router
    create_security_groups

    local role
    for role in "${VM_ROLES[@]}"; do
        create_virtual_machine "$role"
    done

    print_deployment_summary
    log_info "Deployment of client ${CLIENT_NAME} completed"
}

main "$@"
EOF
chmod +x deploy.sh
```

**Explications**
- `set -Eeuo pipefail` : arrêt à la première erreur (`-e`), erreur si variable non définie (`-u`), erreur si une commande d'un `|` échoue (`pipefail`), et `-E` pour que le `trap` marche aussi dans les fonctions.
- `SCRIPT_DIR` : le script trouve ses fichiers même s'il est lancé depuis un autre dossier.
- `# shellcheck source=...` : indique à Shellcheck quel fichier est chargé (ce n'est pas un commentaire décoratif, c'est une directive).
- `trap ... ERR` : en cas d'échec, indique comment nettoyer.

**Premier déploiement réel** (5 minutes environ) :
```bash
source ~/openstack/*openrc*.sh
./deploy.sh test-langard
```
Utiliser un nom de client différent de ton binôme si vous partagez le même projet OpenStack. Relancer la commande une 2e fois doit afficher « already exists » partout, sans erreur.

**Commit n°11 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add deploy.sh
git commit -m "feat: add deploy script"
git push
```

## Étape 11 – Vérifications

**Pourquoi :** la note porte aussi sur l'état réel des ressources. On vérifie tout ce que demande le sujet. Attendre 3 à 5 minutes après le déploiement que cloud-init termine.

Récupérer les IP flottantes (dernière colonne du récapitulatif, ou) :
```bash
openstack server list -c Name -c Networks
```

**Connexion et configuration** (remplacer `<IP_RECETTE>`) :
```bash
ssh -i ~/tp-cloud-keys/admin admin@<IP_RECETTE> 'hostname; cloud-init status; sudo -n true && echo "sudo OK"; dpkg -l vim git curl htop python3 nginx postgresql | grep -c ^ii'
```
Attendu : `recette`, `status: done`, `sudo OK`, `7`.

**Droits de dev :**
```bash
ssh -i ~/tp-cloud-keys/dev dev@<IP_RECETTE> 'sudo -n true && echo "sudo OK"'
ssh -i ~/tp-cloud-keys/dev dev@<IP_PROD> 'sudo -n true && echo "sudo OK" || echo "no sudo"'
```
Attendu : `sudo OK` sur recette, `no sudo` sur preprod et prod.

**Accès à vm-backup par rebond** (sans modifier la config SSH) :
```bash
ssh -i ~/tp-cloud-keys/admin \
    -o ProxyCommand="ssh -i $HOME/tp-cloud-keys/admin -W %h:%p admin@<IP_PROD>" \
    admin@192.168.30.13 'hostname; dpkg -l rsync | grep -c ^ii'
ssh -i ~/tp-cloud-keys/dev \
    -o ProxyCommand="ssh -i $HOME/tp-cloud-keys/dev -W %h:%p dev@<IP_PROD>" \
    dev@192.168.30.13 true
```
Attendu : `backup` et `1`, puis **Permission denied** pour `dev`. `ProxyCommand` passe par prod pour atteindre backup ; l'option `-J` ne permettrait pas de donner la clé du rebond.

**Règles réseau :**
```bash
ping -c 2 <IP_PROD>
nc -zv -w 3 <IP_PREPROD> 5432
nc -zv -w 3 <IP_PROD> 5432
```
Attendu : ping OK, 5432 **ouvert** sur preprod, **fermé** (timeout) sur prod.

**Nommage :**
```bash
openstack server list -c Name
openstack security group list -c Name | grep test-langard
openstack port list -c Name | grep test-langard
```
Tous les noms sont en `monteil.langard.test-langard.<rôle>`.

**Si quelque chose ne va pas**, corriger le code, puis **commit n°14** (un par correction, autant que nécessaire) :
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "fix(cloud-init): describe the fix here in English"
git push
```

## Étape 12 – Script destroy.sh

**Pourquoi :** le sujet demande de tout supprimer avec le même paramètre. On supprime dans l'ordre inverse des dépendances : on ne peut pas supprimer un réseau tant que des ports y sont branchés.

```bash
cat >> lib/functions.sh <<'EOF'

delete_floating_ips() {
    local role floating_ip
    for role in "${VM_ROLES[@]}"; do
        floating_ip="$(find_floating_ip_address "$(build_floating_ip_description "$role")")"
        if [[ -n "$floating_ip" ]]; then
            log_info "Deleting floating IP ${floating_ip}"
            openstack floating ip delete "$floating_ip"
        fi
    done
}

delete_servers() {
    local role server_name
    for role in "${VM_ROLES[@]}"; do
        server_name="$(build_resource_name "$role")"
        if resource_exists "$server_name" server; then
            log_info "Deleting server ${server_name}"
            openstack server delete --wait "$server_name"
        fi
    done
}

delete_ports() {
    local role
    for role in "${VM_ROLES[@]}"; do
        delete_resource_if_exists "$(build_port_name "$role")" port
    done
}

delete_router() {
    local router_name subnet_name
    router_name="$(build_resource_name router)"
    subnet_name="$(build_resource_name subnet)"
    if ! resource_exists "$router_name" router; then
        return 0
    fi
    if resource_exists "$subnet_name" subnet; then
        openstack router remove subnet "$router_name" "$subnet_name" 2>/dev/null \
            || log_info "Subnet ${subnet_name} was not attached to ${router_name}"
    fi
    openstack router unset --external-gateway "$router_name"
    delete_resource_if_exists "$router_name" router
}

delete_network_and_subnet() {
    delete_resource_if_exists "$(build_resource_name subnet)" subnet
    delete_resource_if_exists "$(build_resource_name network)" network
}

delete_security_groups() {
    local role
    for role in "${VM_ROLES[@]}"; do
        delete_resource_if_exists "$(build_security_group_name "$role")" security group
    done
}
EOF

cat > destroy.sh <<'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config/variables.sh
source "${SCRIPT_DIR}/config/variables.sh"
# shellcheck source=lib/functions.sh
source "${SCRIPT_DIR}/lib/functions.sh"

trap 'log_error "Deletion failed. Fix the error above and run the script again."' ERR

main() {
    check_client_name_argument "$@"
    CLIENT_NAME="$1"
    check_openstack_credentials

    delete_floating_ips
    delete_servers
    delete_ports
    delete_router
    delete_network_and_subnet
    delete_security_groups

    log_info "All resources of client ${CLIENT_NAME} have been deleted"
}

main "$@"
EOF
chmod +x destroy.sh
```

**Explications**
- Ordre : IP flottantes, VMs, ports (créés à part, ils ne disparaissent pas avec la VM), routeur (détaché du sous-réseau et de `iwan`), sous-réseau, réseau, groupes de sécurité.
- Chaque suppression teste d'abord l'existence : on peut relancer le script après un échec partiel.

**Test :**
```bash
./destroy.sh test-langard
openstack server list
openstack floating ip list --long -c "Floating IP Address" -c Description
openstack port list -c Name | grep test-langard
openstack security group list -c Name | grep test-langard
openstack network list -c Name | grep test-langard
openstack router list -c Name | grep test-langard
```
Les `grep` ne doivent rien afficher.

**Commit n°12 :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh destroy.sh
git commit -m "feat: add destroy script"
git push
```

## Étape 13 – Pipeline GitLab CI

**Pourquoi :** le sujet demande que Shellcheck vérifie les scripts à chaque push, sur les runners partagés de gitlab.com.

```bash
cat > .gitlab-ci.yml <<'EOF'
stages:
  - lint

shellcheck:
  stage: lint
  image: koalaman/shellcheck-alpine:stable
  script:
    - shellcheck --version
    - shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
EOF
```

**Commit n°13 :**
```bash
git add .gitlab-ci.yml
git commit -m "ci: add shellcheck pipeline"
git push
```
Puis sur GitLab : **Build > Pipelines**, le job `shellcheck` doit être vert. S'il est rouge, cliquer dessus pour lire l'erreur, corriger et faire un commit `fix: ...`.

## Étape 14 – README et rendu (avant le 20/12/2026)

### 14.1 README

**Pourquoi :** le README est noté (objectif, prérequis, utilisation). Il est en anglais comme le code.

````bash
cat > README.md <<'EOF'
# monteil-langard_tp-devops

Automated deployment of a client infrastructure on the IUT OpenStack cloud, written in Bash with the OpenStack CLI and cloud-init.

## Goal

From a single client name, `deploy.sh` creates the whole infrastructure of the client, and `destroy.sh` deletes it:

| VM | Fixed IP | Flavor | Floating IP | Role packages |
|---|---|---|---|---|
| vm-recette | 192.168.30.10 | m1.nano | yes | nginx, postgresql |
| vm-preprod | 192.168.30.11 | m1.micro | yes | nginx, postgresql |
| vm-prod | 192.168.30.12 | m1.micro | yes | nginx, postgresql |
| vm-backup | 192.168.30.13 | m1.nano | no | rsync |

Every resource is named `<student1>.<student2>.<client>.<role>`, for example `monteil.langard.acme.vm-prod`.

## Repository layout

| Path | Content |
|---|---|
| `deploy.sh` | Deploys the infrastructure of a client |
| `destroy.sh` | Deletes every resource of a client |
| `config/variables.sh` | All settings: names, image, flavors, IPs, ports, packages, SSH public keys |
| `lib/functions.sh` | Reusable functions used by both scripts |
| `.gitlab-ci.yml` | Shellcheck pipeline run on every push |

## Prerequisites

- Linux or WSL with Bash 4 or later.
- OpenStack CLI: `sudo apt install python3-openstackclient`.
- An OpenStack application credential (role `member`) and its `openrc` file.
- One SSH key pair per user (`ansible`, `admin`, `dev`); the public keys are set in `config/variables.sh`.

## Usage

```bash
source ~/openstack/<application-credential>-openrc.sh
./deploy.sh <client_name>
./destroy.sh <client_name>
```

The client name must contain only lowercase letters, digits and hyphens. Both scripts can be run again safely: existing resources are skipped.

## Network rules

| VM | Allowed inbound traffic |
|---|---|
| vm-recette, vm-preprod | SSH, HTTP, HTTPS, PostgreSQL, ICMP from anywhere |
| vm-prod | SSH, HTTP, HTTPS, ICMP from anywhere |
| vm-backup | SSH, ICMP from the three other VMs only |

## Users

`ansible` and `admin` can log in to every VM with passwordless sudo. `dev` has sudo on vm-recette, a standard account on vm-preprod and vm-prod, and no account on vm-backup.

## SSH access

```bash
ssh -i ~/tp-cloud-keys/admin admin@<floating_ip>
```

vm-backup has no floating IP and is reached through another VM used as a jump host:

```bash
ssh -i ~/tp-cloud-keys/admin \
    -o ProxyCommand="ssh -i $HOME/tp-cloud-keys/admin -W %h:%p admin@<prod_floating_ip>" \
    admin@192.168.30.13
```

## Work split

Each of us built and tested the whole infrastructure on our own branch (`monteil` and `langard`), then the branches were reviewed and merged through merge requests.

EOF
````

**Commit n°15 :**
```bash
git add README.md
git commit -m "docs: write README with goal, prerequisites and usage"
git push
```

### 14.2 Paragraphe IA générative

**Pourquoi :** le sujet l'exige si une IA a été utilisée. **Adaptez ce texte à ce que vous avez vraiment fait** avant de committer.

```bash
cat >> README.md <<'EOF'
## Use of generative AI

We used Claude (Anthropic) to explain the subject, write a step-by-step procedure and suggest code examples. Every command was tested by hand on the IUT OpenStack before being added to the scripts, every function was read and understood by both of us, and Shellcheck validates the code on every push.
EOF
```

**Commit n°16 :**
```bash
git add README.md
git commit -m "docs: add generative AI usage section"
git push
```

### 14.3 Rendu

1. Vérifier dans GitLab **Manage > Members** : nous deux et le formateur en **Developer**, personne d'autre.
2. Créer la merge request : **Code > Merge requests > New merge request**, source `langard`, cible `main`. L'autre relit puis clique **Merge**.
3. Baptiste fait pareil avec `monteil`. Comme vous avez écrit les mêmes fichiers, GitLab signalera des conflits : décidez ensemble quelle version garder pour chaque fichier (bouton **Resolve conflicts**).
4. Vérifier que le pipeline est vert sur `main` et que `./deploy.sh <client>` puis `./destroy.sh <client>` marchent depuis `main`.
5. Dernier push **au plus tard le 20 décembre 2026**.
6. Préparer l'oral : chacun doit savoir expliquer chaque fonction.

## Récapitulatif des commits

| N° | Étape | Fichiers | Message |
|---|---|---|---|
| 1 | 2 | `.gitignore`, `.gitattributes`, `deploy.sh`, `destroy.sh`, `config/`, `lib/` | `chore: add project structure and git settings` |
| 2 | 4 | `config/variables.sh` | `feat(config): add deployment variables` |
| 3 | 5.1 | `lib/functions.sh` | `feat(lib): add logging and input validation functions` |
| 4 | 5.2 | `lib/functions.sh` | `feat(lib): add resource naming and existence helpers` |
| 5 | 6 | `config/variables.sh`, `lib/functions.sh` | `feat(network): create network, subnet and router` |
| 6 | 7 | `config/variables.sh`, `lib/functions.sh` | `feat(security): add least-privilege security groups` |
| 7 | 8.1 | `config/variables.sh` | `feat(config): add cloud-init packages and user access settings` |
| 8 | 8.2 | `lib/functions.sh` | `feat(cloud-init): generate user-data for each VM` |
| 9 | 9.1 | `lib/functions.sh` | `feat(compute): create ports with fixed IPs and servers` |
| 10 | 9.2 | `lib/functions.sh` | `feat(compute): attach floating IPs and print a deployment summary` |
| 11 | 10 | `deploy.sh` | `feat: add deploy script` |
| 12 | 12 | `lib/functions.sh`, `destroy.sh` | `feat: add destroy script` |
| 13 | 13 | `.gitlab-ci.yml` | `ci: add shellcheck pipeline` |
| 14 | 11 | fichiers corrigés | `fix(<partie>): <correction>` (autant que nécessaire) |
| 15 | 14.1 | `README.md` | `docs: write README with goal, prerequisites and usage` |
| 16 | 14.2 | `README.md` | `docs: add generative AI usage section` |
