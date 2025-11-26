#!/bin/bash
set -e

# Script to set up a local container registry for kind

REGISTRY_NAME="kind-registry"
REGISTRY_PORT="5001"

echo "Setting up local container registry for kind..."

# Detect container runtime
if command -v podman &> /dev/null; then
    CONTAINER_CMD="podman"
    echo "Using Podman as container runtime"
elif command -v docker &> /dev/null; then
    CONTAINER_CMD="docker"
    echo "Using Docker as container runtime"
else
    echo "Error: Neither podman nor docker found. Please install one of them."
    exit 1
fi

# Check if registry already exists
if $CONTAINER_CMD ps -a --format '{{.Names}}' | grep -q "^${REGISTRY_NAME}$"; then
    echo "Registry container already exists. Starting it..."
    $CONTAINER_CMD start ${REGISTRY_NAME} > /dev/null 2>&1 || true
else
    echo "Creating registry container..."
    $CONTAINER_CMD run -d \
        --name ${REGISTRY_NAME} \
        --restart=always \
        -p ${REGISTRY_PORT}:5000 \
        registry:2
fi

# Wait for registry to be ready
echo "Waiting for registry to be ready..."
sleep 2

# Check if registry is running
if $CONTAINER_CMD ps --format '{{.Names}}' | grep -q "^${REGISTRY_NAME}$"; then
    echo "✓ Local registry is running at localhost:${REGISTRY_PORT}"
    echo ""
    echo "To use this registry with kind:"
    echo "1. Create/update your kind cluster with the registry configuration"
    echo "2. Configure your container runtime for insecure registry:"
    echo "   make configure-registry"
    echo "3. Build and push your image:"
    echo "   ${CONTAINER_CMD} build -t localhost:${REGISTRY_PORT}/controller:latest ."
    echo "   ${CONTAINER_CMD} push localhost:${REGISTRY_PORT}/controller:latest"
else
    echo "✗ Failed to start registry"
    exit 1
fi

