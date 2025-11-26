#!/bin/bash
set -e

# Script to configure container runtime for insecure registries

REGISTRY_HOST="localhost:5001"

echo "Configuring container runtime to allow insecure registry: ${REGISTRY_HOST}"
echo ""

# Detect if using podman or docker
if command -v podman &> /dev/null; then
    echo "Detected Podman - configuring registries.conf"
    echo ""

    REGISTRIES_CONF="$HOME/.config/containers/registries.conf"
    REGISTRIES_DIR="$HOME/.config/containers"

    # Create directory if it doesn't exist
    mkdir -p "$REGISTRIES_DIR"

    echo "Creating/updating $REGISTRIES_CONF"

    # Check if file exists and has our registry
    if [[ -f "$REGISTRIES_CONF" ]] && grep -q "$REGISTRY_HOST" "$REGISTRIES_CONF"; then
        echo "Registry $REGISTRY_HOST already configured in $REGISTRIES_CONF"
    else
        # Add insecure registry configuration
        cat >> "$REGISTRIES_CONF" << EOF

# Local development registry
[[registry]]
prefix = "$REGISTRY_HOST"
location = "$REGISTRY_HOST"
insecure = true
EOF
        echo "✓ Added $REGISTRY_HOST to insecure registries in $REGISTRIES_CONF"
    fi

    echo ""
    echo "You can now push images to the local registry:"
    echo "  podman push ${REGISTRY_HOST}/controller:latest"

elif command -v docker &> /dev/null; then
    echo "Detected Docker - please configure Docker Desktop:"
    echo ""
    echo "For Docker Desktop on macOS:"
    echo "1. Open Docker Desktop"
    echo "2. Go to Settings (gear icon)"
    echo "3. Go to 'Docker Engine' tab"
    echo "4. Add the following to the JSON configuration:"
    echo ""
    echo '{'
    echo '  "insecure-registries": ["'${REGISTRY_HOST}'"]'
    echo '}'
    echo ""
    echo "5. Click 'Apply & Restart'"
    echo ""
    echo "After restarting Docker, you can push images to the local registry:"
    echo "  docker push ${REGISTRY_HOST}/controller:latest"

else
    echo "Neither podman nor docker found. Please install one of them."
    exit 1
fi
