#!/bin/bash
set -e

# Script to configure kind cluster to use local registry as default mirror

CLUSTER_NAME="${1:-kind}"
REGISTRY_NAME="kind-registry"
REGISTRY_PORT="5001"

echo "Configuring kind cluster '${CLUSTER_NAME}' to use local registry as mirror..."

# Check if cluster exists
if ! kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
    echo "Error: Kind cluster '${CLUSTER_NAME}' not found."
    echo "Available clusters:"
    kind get clusters
    echo ""
    echo "Create it first with: make kind-create"
    exit 1
fi

# Check if cluster container is running
CONTAINER_NAME="${CLUSTER_NAME}-control-plane"
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Kind cluster '${CLUSTER_NAME}' exists but is not running."
    echo "Starting the cluster..."
    docker start ${CONTAINER_NAME}

    # Wait for cluster to be ready
    echo "Waiting for cluster to be ready..."
    sleep 10

    # Verify it's running
    if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        echo "Error: Failed to start cluster container '${CONTAINER_NAME}'"
        exit 1
    fi

    echo "✓ Cluster is now running"
fi

# Check if registry is running
REGISTRY_RUNNING=false
if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${REGISTRY_NAME}$"; then
    REGISTRY_RUNNING=true
elif command -v podman &> /dev/null && podman ps --format '{{.Names}}' 2>/dev/null | grep -q "^${REGISTRY_NAME}$"; then
    REGISTRY_RUNNING=true
fi

if [ "$REGISTRY_RUNNING" = false ]; then
    echo "Error: Registry '${REGISTRY_NAME}' is not running."
    echo "Start it first with: make setup-local-registry"
    exit 1
fi

echo "Creating containerd registry configuration..."

# Create the registry configuration directory in the kind node
docker exec -i ${CLUSTER_NAME}-control-plane mkdir -p /etc/containerd/certs.d/docker.io
docker exec -i ${CLUSTER_NAME}-control-plane mkdir -p /etc/containerd/certs.d/localhost:${REGISTRY_PORT}

# Configure docker.io to use local registry as primary mirror
docker exec -i ${CLUSTER_NAME}-control-plane tee /etc/containerd/certs.d/docker.io/hosts.toml > /dev/null <<EOF
server = "https://registry-1.docker.io"

[host."http://${REGISTRY_NAME}:5000"]
  capabilities = ["pull", "resolve", "push"]
  skip_verify = true

[host."https://registry-1.docker.io"]
  capabilities = ["pull", "resolve"]
EOF

# Configure localhost registry
docker exec -i ${CLUSTER_NAME}-control-plane tee /etc/containerd/certs.d/localhost:${REGISTRY_PORT}/hosts.toml > /dev/null <<EOF
server = "http://${REGISTRY_NAME}:5000"

[host."http://${REGISTRY_NAME}:5000"]
  capabilities = ["pull", "resolve", "push"]
  skip_verify = true
EOF

# Restart containerd to pick up the new configuration
echo "Restarting containerd in kind cluster..."
docker exec -i ${CLUSTER_NAME}-control-plane systemctl restart containerd

# Wait for containerd to be ready
echo "Waiting for containerd to restart..."
sleep 5

# Verify configuration
echo "Verifying registry configuration..."
if docker exec -i ${CLUSTER_NAME}-control-plane crictl info | grep -q "registry"; then
    echo "✓ Registry configuration applied successfully"
else
    echo "⚠ Warning: Could not verify registry configuration"
fi

echo ""
echo "Registry mirror configuration complete!"
echo ""
echo "The kind cluster will now:"
echo "1. Try to pull images from local registry (${REGISTRY_NAME}:5000) first"
echo "2. Fall back to docker.io if image not found locally"
echo ""
echo "To test, try pulling an image that exists in your local registry:"
echo "  kubectl run test --image=localhost:${REGISTRY_PORT}/controller:latest"
