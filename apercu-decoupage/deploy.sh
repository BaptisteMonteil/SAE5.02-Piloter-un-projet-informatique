#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config/variables.sh
source "${SCRIPT_DIR}/config/variables.sh"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"
# shellcheck source=lib/network.sh
source "${SCRIPT_DIR}/lib/network.sh"
# shellcheck source=lib/cloud_init.sh
source "${SCRIPT_DIR}/lib/cloud_init.sh"
# shellcheck source=lib/servers.sh
source "${SCRIPT_DIR}/lib/servers.sh"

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
