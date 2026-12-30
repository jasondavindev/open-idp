#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: $0 <namespace> <pod> [container]" >&2
  exit 2
}

if (( $# < 2 || $# > 3 )); then
  usage
fi

for command in kubectl docker jq; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required command not found: $command" >&2
    exit 1
  fi
done

namespace=$1
pod=$2
container=${3:-}
context=$(kubectl config current-context)
if [[ $context != kind-* ]]; then
  echo "This script requires a kind cluster; current context: $context" >&2
  exit 1
fi

pod_json=$(kubectl -n "$namespace" get pod "$pod" -o json)
if [[ $(jq -r '.status.phase' <<< "$pod_json") != Running ]]; then
  echo "Pod $namespace/$pod must be Running." >&2
  exit 1
fi

if [[ $(jq -r '.spec.restartPolicy' <<< "$pod_json") == Never ]]; then
  echo "Pod $namespace/$pod uses restartPolicy Never." >&2
  exit 1
fi

if [[ -z $container ]]; then
  if [[ $(jq '.spec.containers | length' <<< "$pod_json") != 1 ]]; then
    echo "The pod has multiple containers; specify a container name." >&2
    exit 1
  fi
  container=$(jq -r '.spec.containers[0].name' <<< "$pod_json")
fi

if ! jq -e --arg container "$container" 'any(.spec.containers[]; .name == $container)' <<< "$pod_json" >/dev/null; then
  echo "Container $container does not exist in pod $namespace/$pod." >&2
  exit 1
fi

pod_uid=$(jq -r '.metadata.uid' <<< "$pod_json")
node=$(jq -r '.spec.nodeName' <<< "$pod_json")
container_id=$(jq -r --arg container "$container" '.status.containerStatuses[]? | select(.name == $container) | .containerID' <<< "$pod_json")
before=$(jq -r --arg container "$container" '.status.containerStatuses[]? | select(.name == $container) | .restartCount' <<< "$pod_json")

if [[ $container_id != containerd://* || ! $before =~ ^[0-9]+$ ]]; then
  echo "Could not identify the running container or its restart count." >&2
  exit 1
fi

kind_cluster=$(docker inspect "$node" --format '{{ index .Config.Labels "io.x-k8s.kind.cluster" }}')
if [[ $kind_cluster != "${context#kind-}" ]]; then
  echo "Docker node $node does not belong to cluster $context." >&2
  exit 1
fi

echo "Restarting $namespace/$pod (container $container, current restart count: $before)..."
docker exec "$node" crictl stop --timeout 0 "${container_id#containerd://}"

for (( attempt = 1; attempt <= 60; attempt++ )); do
  sleep 2
  current_json=$(kubectl -n "$namespace" get pod "$pod" -o json)
  if [[ $(jq -r '.metadata.uid' <<< "$current_json") != "$pod_uid" ]]; then
    echo "The pod was replaced; cannot confirm a restart in the same pod." >&2
    exit 1
  fi

  after=$(jq -r --arg container "$container" '.status.containerStatuses[]? | select(.name == $container) | .restartCount' <<< "$current_json")
  if [[ $after =~ ^[0-9]+$ ]] && (( after > before )); then
    echo "Restart confirmed: $before -> $after. Wait for metric collection and the next alert evaluation."
    exit 0
  fi
done

echo "The restart count did not increase within 120 seconds." >&2
exit 1
