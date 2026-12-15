#!/usr/bin/env bash
#
# Deploy ACS (Central + SecuredCluster) to a long-running cluster using roxie.
# Most configuration is in roxie-config.yaml alongside this script.
#
# When running locally there should be a kubeconfig created.
# When running locally there are some environment variables that should be set
#
# export NAME=<cluster name>
# export KUBECONFIG=/tmp/${NAME}/kubeconfig
#
# export MAIN_IMAGE_TAG=<tag>
# export MONITORING_SUPPORT=true
# export ROX_ADMIN_USERNAME=admin
# export STACKROX_DIR=<stackrox dir>
# export PAGERDUTY_INTEGRATION_KEY=<PagerDuty release engineering integration key>
# export REGISTRY_USERNAME=<quay.io username>
# export REGISTRY_PASSWORD=<quay.io password>
#
# export GITHUB_OUTPUT=delete-log-github-output.txt
# export GITHUB_STEP_SUMMARY=delete-log-start-acs.txt

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if kubectl -n stackrox get deploy/central; then
  gh_log error "Central is already running. It means that you are trying to deploy ACS to a cluster where it is already deployed. This can happen if you try to create a long-running cluster for a release candidate when the such a cluster already exists. Try looking for another workflow that created the cluster."
  exit 1
fi

gh_log notice "Deploying ACS with roxie..."
roxie_envrc="$(mktemp)"
roxie deploy \
    --verbose \
    --tag "$MAIN_IMAGE_TAG" \
    --config "${SCRIPT_DIR}/roxie-config.yaml" \
    --envrc "$roxie_envrc" \
    --early-readiness

# shellcheck source=/dev/null
source "$roxie_envrc"
rm -f "$roxie_envrc"
CENTRAL_IP="${API_ENDPOINT%:*}"
gh_log notice "CENTRAL_IP=$CENTRAL_IP"

if [[ "${MONITORING_SUPPORT:-}" == "true" ]]; then
    gh_log notice "Deploying monitoring stack..."
    monitoring_values="$(mktemp)"
    # An unset PAGERDUTY_INTEGRATION_KEY makes envsubst emit an empty service_key,
    # which Alertmanager rejects at startup and then crash-loops.
    export PAGERDUTY_INTEGRATION_KEY="${PAGERDUTY_INTEGRATION_KEY:-dummy-key-for-dev}"
    envsubst < "${STACKROX_DIR}/deploy/charts/monitoring/values.yaml" > "$monitoring_values"
    helm dependency update "${STACKROX_DIR}/deploy/charts/monitoring"
    helm upgrade -n stackrox --install stackrox-monitoring \
        "${STACKROX_DIR}/deploy/charts/monitoring" \
        --values "$monitoring_values" \
        --set persistence.type=pvc \
        --set exposure.type=none
    rm -f "$monitoring_values"
fi

# Don't mask the password: masked values are not passed to the runner.
gh_output rox-password "$ROX_ADMIN_PASSWORD"
gh_output central-ip "$CENTRAL_IP"
gh_output ca-cert "$(base64 -w0 < "$ROX_CA_CERT_FILE")"

gh_log notice "Creating access-rhacs secret with the username and the password..."
kubectl -n stackrox create secret generic access-rhacs \
    --from-literal="username=${ROX_ADMIN_USERNAME}" \
    --from-literal="password=${ROX_ADMIN_PASSWORD}" \
    --from-literal="central_url=https://${CENTRAL_IP}"

POLICIES_DIR="${STACKROX_DIR}/scripts/release-tools/long-running-cluster/policies"
policy_failure=false
if [[ -d "$POLICIES_DIR" ]]; then
    shopt -s nullglob
    policy_files=("$POLICIES_DIR"/*.yaml)
    shopt -u nullglob
    if [[ ${#policy_files[@]} -eq 0 ]]; then
        gh_log notice "No YAML policy files found in ${POLICIES_DIR}, skipping."
    else
        gh_log notice "Applying security policies from ${POLICIES_DIR}..."
        for policy_file in "${policy_files[@]}"; do
            if kubectl apply -f "$policy_file"; then
                gh_log notice "Applied security policy: $(basename "$policy_file")"
            else
                gh_log error "Failed to apply security policy: $(basename "$policy_file")"
                policy_failure=true
            fi
        done
    fi
else
    gh_log notice "No security policies directory found at ${POLICIES_DIR}, skipping."
fi

if [[ "$policy_failure" == "true" ]]; then
    gh_log error "One or more security policies failed to apply. Exiting."
    exit 1
fi

gh_summary <<EOSUMMARY
Long-running GKE cluster ${NAME//./-} has been patched.
Access it by running:
\`\`\`
./scripts/release-tools/setup-central-access.sh ${NAME//./-}
\`\`\`
from your local machine.
EOSUMMARY
