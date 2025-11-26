#!/bin/bash
set -e

# Complete setup script for local development environment with registry mirroring

CLUSTER_NAME="${1:-kind}"
REGISTRY_NAME="kind-registry"
REGISTRY_PORT="5001"

echo "Setting up complete local development environment..."
echo "This will:"
echo "1. Set up local registry"
echo "2. Configure container runtime"
echo "3. Create kind cluster with registry support"
echo "4. Configure registry mirroring"
echo ""

# Step 1: Set up local registry
echo "=== Step 1: Setting up local registry ==="
./scripts/setup-local-registry.sh

# Step 2: Configure container runtime
echo ""
echo "=== Step 2: Configuring container runtime ==="
./scripts/configure-docker-insecure.sh

# Step 3: Create kind cluster
echo ""
echo "=== Step 3: Creating kind cluster ==="
./scripts/kind-with-registry.sh ${CLUSTER_NAME}

# Step 4: Configure registry mirroring
echo ""
echo "=== Step 4: Configuring registry mirroring ==="
./scripts/configure-kind-registry-mirror.sh ${CLUSTER_NAME}

