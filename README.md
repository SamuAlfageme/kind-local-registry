# Local Registry Setup for Kind

This directory contains scripts to set up a local Docker registry for use with kind (Kubernetes in Docker).

## Quick Start

1. **Set up the local registry:**
   ```bash
   make setup-local-registry
   # or
   ./scripts/setup-local-registry.sh
   ```

2. **Configure container runtime for insecure registry:**
   ```bash
   make configure-registry
   # or
   ./scripts/configure-docker-insecure.sh
   ```

   This automatically configures Podman or Docker for the insecure registry.

3. **Create a kind cluster with registry support:**
   ```bash
   make kind-create
   # or
   ./scripts/kind-with-registry.sh
   ```

## Advanced: Registry Mirroring

For an even better local development experience, you can configure the kind cluster to use your local registry as the default mirror for docker.io. This means:

- Images are pulled from your local registry first
- Falls back to docker.io if not found locally
- You can use short image names like `controller:latest`

### Complete Setup (Recommended)

```bash
make setup-complete-env
```

This runs the complete setup including registry mirroring.

### Manual Registry Mirroring Setup

If you already have a cluster, you can add mirroring:

```bash
make kind-configure-mirror
make deploy-local-mirror  # Uses short image names
```

## Manual Steps

If you prefer to do it manually:

### 1. Start Local Registry

```bash
docker run -d \
  --name kind-registry \
  --restart=always \
  -p 5001:5000 \
  registry:2
```

### 2. Create Kind Cluster

```bash
kind create cluster --config=- <<EOF
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
containers:
- role: control-plane
  extraPortMappings:
  - containerPort: 5000
    hostPort: 5001
    protocol: TCP
EOF
```

### 3. Connect Registry to Kind Network

```bash
docker network connect kind kind-registry
```

### 4. Configure Cluster to Use Registry

```bash
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: local-registry-hosting
  namespace: kube-public
data:
  localRegistryHosting.v1: |
    host: "localhost:5001"
    help: "https://kind.sigs.k8s.io/docs/user/local-registry/"
EOF
```

### 5. Build and Push Image

```bash
docker build -t localhost:5001/controller:latest .
docker push localhost:5001/controller:latest
```

### 6. Deploy

```bash
cd config/manager && kustomize edit set image controller=localhost:5001/controller:latest
kustomize build config/default | kubectl apply -f -
```

## Troubleshooting

### Registry not accessible from kind

If the registry is not accessible from within the kind cluster:

1. Make sure the registry container is running:
   ```bash
   docker ps | grep kind-registry
   ```

2. Verify the registry is connected to the kind network:
   ```bash
   docker network inspect kind | grep kind-registry
   ```

3. Test from within a kind node:
   ```bash
   docker exec -it kind-control-plane curl http://kind-registry:5000/v2/
   ```

### Image pull errors

If you see image pull errors:

1. Verify the image was pushed:
   ```bash
   curl http://localhost:5001/v2/_catalog
   ```

2. Check the image name in your deployment:
   ```bash
   kubectl get deployment -n system controller-manager -o jsonpath='{.spec.template.spec.containers[0].image}'
   ```

3. Ensure the image name matches exactly (including `localhost:5001` prefix)

