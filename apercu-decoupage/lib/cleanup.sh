#!/usr/bin/env bash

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
