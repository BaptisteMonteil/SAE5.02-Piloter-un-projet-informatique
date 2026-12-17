#!/usr/bin/env bash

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
