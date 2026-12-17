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

build_resource_name() {
    local role="$1"
    echo "${STUDENT1_NAME}.${STUDENT2_NAME}.${CLIENT_NAME}.${role}"
}

build_security_group_name() {
    local role="$1"
    build_resource_name "sg-${role#vm-}"
}

build_port_name() {
    local role="$1"
    build_resource_name "port-${role#vm-}"
}

build_floating_ip_description() {
    local role="$1"
    build_resource_name "fip-${role#vm-}"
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

find_floating_ip_address() {
    local description="$1"
    openstack floating ip list --long -f value -c "Floating IP Address" -c Description \
        | awk -v description="$description" '$2 == description { print $1 }'
}
