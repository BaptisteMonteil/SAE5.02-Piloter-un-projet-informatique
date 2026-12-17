#!/usr/bin/env bash
# shellcheck disable=SC2034

STUDENT1_NAME="monteil"
STUDENT2_NAME="langard"

IMAGE_NAME="debian-13-generic-cloud-v2026.02"
EXTERNAL_NETWORK_ID="6f25282c-0ad5-4f3d-bba0-563d09c7f6b8"
DNS_SERVER="10.26.255.253"
SUBNET_CIDR="192.168.30.0/24"
SUBNET_ALLOCATION_POOL="start=192.168.30.100,end=192.168.30.200"

VM_ROLES=("vm-recette" "vm-preprod" "vm-prod" "vm-backup")
declare -A VM_FIXED_IP=(        [vm-recette]="192.168.30.10" [vm-preprod]="192.168.30.11" [vm-prod]="192.168.30.12" [vm-backup]="192.168.30.13" )
declare -A VM_FLAVOR=(          [vm-recette]="m1.nano"       [vm-preprod]="m1.micro"      [vm-prod]="m1.micro"      [vm-backup]="m1.nano" )
declare -A VM_HAS_FLOATING_IP=( [vm-recette]="true"          [vm-preprod]="true"          [vm-prod]="true"          [vm-backup]="false" )

PUBLIC_SOURCE_CIDR="0.0.0.0/0"
declare -A VM_ALLOWED_TCP_PORTS=( [vm-recette]="22 80 443 5432" [vm-preprod]="22 80 443 5432" [vm-prod]="22 80 443" [vm-backup]="22" )

COMMON_PACKAGES=("vim" "git" "curl" "htop" "python3")
declare -A VM_ROLE_PACKAGES=( [vm-recette]="nginx postgresql" [vm-preprod]="nginx postgresql" [vm-prod]="nginx postgresql" [vm-backup]="rsync" )

PASSWORDLESS_SUDO_RULE="ALL=(ALL) NOPASSWD:ALL"
declare -A DEV_USER_ACCESS=( [vm-recette]="sudo" [vm-preprod]="no-sudo" [vm-prod]="no-sudo" [vm-backup]="none" )

ANSIBLE_SSH_PUBLIC_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAamvMtr23uWvTItiRTzdeEh0Bcsm3Dwyul3thbgZyh5 ansible"
ADMIN_SSH_PUBLIC_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAaSbsNLSRSKKipqA7cvRO3fE0QGq1x3JeHpdiSHQ3e admin"
DEV_SSH_PUBLIC_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBtbxovRQER9kluQGhfueGNIIpo6CCiSTUHwpTWAJj0n dev"
