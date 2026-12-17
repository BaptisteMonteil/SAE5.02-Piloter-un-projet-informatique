# Reprise : ce qu'il reste à faire (état de `main` au 17/12)

Ce document part de l'état actuel du dépôt GitLab et donne **dans l'ordre** : quoi faire, comment valider, le commit sur ta branche `monteil`, puis la fusion dans `main`.
Le code est le même que dans la [procédure complète](PROCEDURE.md), qui garde les explications détaillées de chaque ligne.

## Où tu en es

| Fichier | État sur `main` | À faire |
|---|---|---|
| `.gitignore`, `.gitattributes` | ✅ OK | rien |
| `config/variables.sh` | ✅ base OK | ajouter quelques variables (étapes R1, R2) |
| `lib/functions.sh` | ⚠️ partiel : utilise `log_info` qui n'existe pas, pas de vérifications, pas d'idempotence pour subnet/routeur/groupes | réécrire (R1) puis compléter (R3 à R5, R7) |
| `deploy.sh` | ⚠️ charge les fichiers mais ne fait rien | compléter (R6) |
| `destroy.sh` | ❌ vide | écrire (R7) |
| `.gitlab-ci.yml` | ❌ absent | créer (R8) |
| `README.md` | ❌ à écrire | R9 |

## Comment on travaille à chaque étape

1. Tu modifies les fichiers sur ta branche `monteil`.
2. Tu valides : **Shellcheck ne doit rien afficher**, plus le test indiqué.
3. Tu commites et pousses sur `monteil`.
4. Tu fusionnes `monteil` dans `main` et tu pousses `main`, puis tu reviens sur `monteil`.

Avant chaque session de travail, dans le terminal WSL :
```bash
cd ~/monteil-langard_tp-devops
source ~/openstack/*openrc*.sh
```

---

## R0 – Remettre ta branche à jour avec `main`

Tes derniers commits sont sur `main` : on aligne `monteil` dessus avant de continuer.
```bash
git status
git fetch origin
git switch main
git pull
git switch monteil 2>/dev/null || git switch -c monteil
git merge --no-edit main
git log --oneline -3
```
**Validation :** `git status` dit « nothing to commit, working tree clean » (sinon, commite ou annule d'abord tes modifications en cours), et `git log` affiche en haut le commit `feat: add deploy script`.
Si `git merge` annonce un **conflit**, arrête-toi et envoie-moi la sortie.

## R1 – Réécrire les fonctions de base, réseau et sécurité

**Pourquoi :** ton `functions.sh` appelle `log_info` qui n'existe pas (le script planterait), n'a pas les vérifications d'entrée, et recréerait en double le sous-réseau, le routeur et les groupes si on relance. On le réécrit proprement.

Le premier bloc **remplace** tout le fichier, les suivants ajoutent à la fin :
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

**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
grep -c "()" lib/functions.sh
tail -5 config/variables.sh
bash -c 'source config/variables.sh; source lib/functions.sh; CLIENT_NAME=test-monteil; check_openstack_credentials; create_network; create_subnet; create_router; create_security_groups'
bash -c 'source config/variables.sh; source lib/functions.sh; CLIENT_NAME=test-monteil; create_network; create_subnet; create_router; create_security_groups'
openstack security group rule list monteil.langard.test-monteil.sg-backup -c "IP Range" -c "Port Range"
```
Attendu : Shellcheck muet, 17 fonctions, `SUBNET_ALLOCATION_POOL`, `PUBLIC_SOURCE_CIDR` et `VM_ALLOWED_TCP_PORTS` en fin de fichier de variables. Le premier `bash -c` crée réseau, sous-réseau, routeur et 4 groupes ; le second n'affiche que des « already exists ». Le groupe backup n'autorise que 192.168.30.10, .11 et .12 (plus les 2 règles sortantes par défaut).

**Commit :**
```bash
git add lib/functions.sh config/variables.sh
git commit -m "refactor(lib): add logging and input checks, make network and security functions idempotent"
git push -u origin monteil
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## R2 – Variables cloud-init

**Pourquoi :** paquets par VM et droits de `dev` décrits dans les variables, pas dans le code.
```bash
sed -i '/^WEB_SERVER_PACKAGES=/d; /^BACKUP_SERVER_PACKAGES=/d' config/variables.sh

cat >> config/variables.sh <<'EOF'

declare -A VM_ROLE_PACKAGES=( [vm-recette]="nginx postgresql" [vm-preprod]="nginx postgresql" [vm-prod]="nginx postgresql" [vm-backup]="rsync" )
PASSWORDLESS_SUDO_RULE="ALL=(ALL) NOPASSWD:ALL"
declare -A DEV_USER_ACCESS=( [vm-recette]="sudo" [vm-preprod]="no-sudo" [vm-prod]="no-sudo" [vm-backup]="none" )
EOF
```
**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
grep -c "SERVER_PACKAGES" config/variables.sh
tail -3 config/variables.sh
```
Attendu : `0` (les deux anciennes listes ont disparu) et les trois nouvelles lignes `VM_ROLE_PACKAGES`, `PASSWORDLESS_SUDO_RULE`, `DEV_USER_ACCESS`.

**Commit :**
```bash
git add config/variables.sh
git commit -m "feat(config): add cloud-init packages and user access settings"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## R3 – Génération du user-data cloud-init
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
**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
for role in vm-recette vm-prod vm-backup; do
    bash -c "source config/variables.sh; source lib/functions.sh; generate_cloud_init_user_data $role /tmp/user-data-$role.yaml"
done
cat /tmp/user-data-vm-recette.yaml
grep -A4 "name: dev" /tmp/user-data-vm-prod.yaml
grep -c "name: dev" /tmp/user-data-vm-backup.yaml
```
Attendu : recette a `hostname: recette`, nginx + postgresql et `dev` **avec** une ligne `sudo` ; prod a `dev` **sans** `sudo` ; backup affiche `0` (pas de `dev`) et contient `rsync`.

**Commit :**
```bash
git add lib/functions.sh
git commit -m "feat(cloud-init): generate user-data for each VM"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## R4 – Ports et serveurs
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
**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
bash -c 'source config/variables.sh; source lib/functions.sh; CLIENT_NAME=test-monteil; create_port_with_fixed_ip vm-backup; create_server vm-backup'
openstack server show monteil.langard.test-monteil.vm-backup -c status -c addresses -c security_groups
```
Attendu : `ACTIVE`, adresse `192.168.30.13`, seul le groupe `sg-backup`.

**Commit :**
```bash
git add lib/functions.sh
git commit -m "feat(compute): create ports with fixed IPs and servers"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## R5 – IP flottantes et récapitulatif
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
**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
bash -c 'source config/variables.sh; source lib/functions.sh; CLIENT_NAME=test-monteil; create_virtual_machine vm-prod; print_deployment_summary'
```
Attendu : vm-prod créée avec une IP flottante, affichée dans le récapitulatif ; vm-backup avec `none`.

**Commit :**
```bash
git add lib/functions.sh
git commit -m "feat(compute): attach floating IPs and print a deployment summary"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## R6 – Compléter deploy.sh et déployer pour de vrai

Le bloc **remplace** ton `deploy.sh` actuel :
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
**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
./deploy.sh
./deploy.sh "Bad Name"
./deploy.sh test-monteil
./deploy.sh test-monteil
```
Attendu : les deux premiers affichent une erreur claire (usage, nom invalide) ; le 3e termine les VMs restantes et affiche le récapitulatif avec 3 IP flottantes ; le 4e n'affiche que des « already exists ».

Puis, **3 à 5 minutes après** (le temps que cloud-init finisse), les vérifications de la [procédure, étape 11](PROCEDURE.md#étape-11--vérifications) : connexion `admin`, `cloud-init status` à `done`, droits de `dev`, rebond vers backup, port 5432 fermé sur prod, nommage.

**Commit :**
```bash
git add deploy.sh
git commit -m "feat: complete deploy script with error handling"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

Si une vérification échoue : corrige, puis un commit par correction, par exemple :
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
git add lib/functions.sh
git commit -m "fix(cloud-init): describe the fix in English"
git push
```
suivi de la même fusion dans `main`.

## R7 – Script destroy.sh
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
**Validation :**
```bash
shellcheck -x deploy.sh destroy.sh config/*.sh lib/*.sh
./destroy.sh test-monteil
./destroy.sh test-monteil
openstack server list -c Name | grep test-monteil
openstack port list -c Name | grep test-monteil
openstack security group list -c Name | grep test-monteil
openstack network list -c Name | grep test-monteil
openstack router list -c Name | grep test-monteil
openstack floating ip list --long -c "Floating IP Address" -c Description | grep test-monteil
```
Attendu : le 1er `destroy` supprime tout, le 2e ne fait rien sans erreur, et **aucun** `grep` n'affiche quoi que ce soit.
Puis un cycle complet pour être sûr : `./deploy.sh test-monteil && ./destroy.sh test-monteil`.

**Commit :**
```bash
git add lib/functions.sh destroy.sh
git commit -m "feat: add destroy script"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## R8 – Pipeline GitLab CI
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
**Commit :**
```bash
git add .gitlab-ci.yml
git commit -m "ci: add shellcheck pipeline"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

**Validation :** GitLab > **Build > Pipelines** : le job `shellcheck` est **vert** sur `monteil` et sur `main`.

## R9 – README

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
**Validation :** ouvrir le dépôt sur GitLab, le README s'affiche avec ses tableaux.

**Commit :**
```bash
git add README.md
git commit -m "docs: write README with goal, prerequisites and usage"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

Paragraphe IA (obligatoire si vous avez utilisé une IA, **à adapter** à ce que vous avez réellement fait) :
```bash
cat >> README.md <<'EOF'
## Use of generative AI

We used Claude (Anthropic) to explain the subject, write a step-by-step procedure and suggest code examples. Every command was tested by hand on the IUT OpenStack before being added to the scripts, every function was read and understood by both of us, and Shellcheck validates the code on every push.
EOF
```
```bash
git add README.md
git commit -m "docs: add generative AI usage section"
git push
```
**Fusion dans `main` :**
```bash
git switch main
git pull
git merge --no-edit monteil
git push
git switch monteil
```

## Avant le 20/12/2026

- [ ] GitLab **Manage > Members** : vous deux + le formateur en **Developer**, personne d'autre.
- [ ] Pipeline vert sur `main`.
- [ ] Depuis `main` : `./deploy.sh <client>` puis `./destroy.sh <client>` fonctionnent.
- [ ] Plus aucune ressource de test sur OpenStack (`./destroy.sh test-monteil`).
- [ ] Chacun sait expliquer chaque fonction à l'oral.
