#!/bin/bash
set -e

# Script to create a kind cluster configured to use the local registry

CLUSTER_NAME="${1:-kind}"
REGISTRY_NAME="kind-registry"
REGISTRY_PORT="5001"

echo "Creating kind cluster '${CLUSTER_NAME}' with local registry support..."

# Create kind cluster configuration
cat <<EOF | kind create cluster --name ${CLUSTER_NAME} --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
containerdConfigPatches:
- |-
  [plugins."io.containerd.grpc.v1.cri".registry]
    config_path = "/etc/containerd/certs.d"
  [plugins."io.containerd.grpc.v1.cri".registry.mirrors]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."docker.io"]
      endpoint = ["http://${REGISTRY_NAME}:5000", "https://registry-1.docker.io"]
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."localhost:${REGISTRY_PORT}"]
      endpoint = ["http://${REGISTRY_NAME}:5000"]
  [plugins."io.containerd.grpc.v1.cri".registry.configs]
    [plugins."io.containerd.grpc.v1.cri".registry.configs."${REGISTRY_NAME}:5000".tls]
      insecure_skip_verify = true
    [plugins."io.containerd.grpc.v1.cri".registry.configs."localhost:${REGISTRY_PORT}".tls]
      insecure_skip_verify = true
nodes:
- role: control-plane
  extraPortMappings:
  - containerPort: 5000
    hostPort: ${REGISTRY_PORT}
    protocol: TCP
  extraMounts:
  - hostPath: /var/run/docker.sock
    containerPath: /var/run/docker.sock
EOF

# Connect the registry to the kind network
echo "Connecting registry to kind network..."
docker network connect kind ${REGISTRY_NAME} 2>/dev/null || \
    docker network connect kind-${CLUSTER_NAME} ${REGISTRY_NAME} 2>/dev/null || \
    echo "Note: Registry may already be connected to the network"

# Configure the cluster to use the local registry
echo "Configuring cluster to use local registry..."
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: local-registry-hosting
  namespace: kube-public
data:
  localRegistryHosting.v1: |
    host: "localhost:${REGISTRY_PORT}"
    help: "https://kind.sigs.k8s.io/docs/user/local-registry/"
EOF

echo "✓ Kind cluster '${CLUSTER_NAME}' is ready with local registry support"
echo ""
echo "Registry endpoint: localhost:${REGISTRY_PORT}"
echo "Use 'localhost:${REGISTRY_PORT}/controller:latest' as your image name"

