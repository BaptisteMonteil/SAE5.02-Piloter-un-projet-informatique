#!/usr/bin/env bash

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
