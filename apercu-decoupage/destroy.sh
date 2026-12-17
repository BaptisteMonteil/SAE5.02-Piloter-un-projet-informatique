#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config/variables.sh
source "${SCRIPT_DIR}/config/variables.sh"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"
# shellcheck source=lib/cleanup.sh
source "${SCRIPT_DIR}/lib/cleanup.sh"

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
