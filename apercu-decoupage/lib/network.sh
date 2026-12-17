#!/usr/bin/env bash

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
