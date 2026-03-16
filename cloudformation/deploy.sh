#!/usr/bin/env bash
# deploy.sh — Deploy or update the docker-redis CloudFormation stack
#
# Usage:
#   ./cloudformation/deploy.sh \
#       --vpc-id vpc-xxxx \
#       --subnet-id subnet-xxxx \
#       --git-repo https://github.com/USER/REPO.git
#
# Optional flags:
#   --stack-name    (default: docker-redis-stack)
#   --region        (default: eu-north-1)
#   --instance-type (default: t4g.small)
#   --branch        (default: main)
#   --env           (default: test)
#   --key-pair      (EC2 key pair name for SSH; omit to use SSM only)
#   --admin-cidr    (CIDR for SSH access; default 0.0.0.0/0)

set -euo pipefail

# ---- Defaults ---------------------------------------------------------------
STACK_NAME="docker-redis-stack"
REGION="eu-north-1"
INSTANCE_TYPE="t4g.small"
BRANCH="main"
ENVIRONMENT="test"
KEY_PAIR=""
ADMIN_CIDR="0.0.0.0/0"
VPC_ID=""
SUBNET_ID=""
GIT_REPO=""

# ---- Argument parsing -------------------------------------------------------
while [[ $# -gt 0 ]]; do
  case "$1" in
    --stack-name)    STACK_NAME="$2";    shift 2 ;;
    --region)        REGION="$2";        shift 2 ;;
    --instance-type) INSTANCE_TYPE="$2"; shift 2 ;;
    --branch)        BRANCH="$2";        shift 2 ;;
    --env)           ENVIRONMENT="$2";   shift 2 ;;
    --key-pair)      KEY_PAIR="$2";      shift 2 ;;
    --admin-cidr)    ADMIN_CIDR="$2";    shift 2 ;;
    --vpc-id)        VPC_ID="$2";        shift 2 ;;
    --subnet-id)     SUBNET_ID="$2";     shift 2 ;;
    --git-repo)      GIT_REPO="$2";      shift 2 ;;
    *) echo "Unknown argument: $1"; exit 1 ;;
  esac
done

# ---- Validate required args -------------------------------------------------
for var in VPC_ID SUBNET_ID GIT_REPO; do
  if [[ -z "${!var}" ]]; then
    echo "ERROR: --${var//_/-} is required" | tr '[:upper:]' '[:lower:]'
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/template.yaml"

# ---- Build parameter overrides ----------------------------------------------
PARAMS=(
  "ParameterKey=InstanceType,ParameterValue=${INSTANCE_TYPE}"
  "ParameterKey=VpcId,ParameterValue=${VPC_ID}"
  "ParameterKey=SubnetId,ParameterValue=${SUBNET_ID}"
  "ParameterKey=GitRepoUrl,ParameterValue=${GIT_REPO}"
  "ParameterKey=AnsibleBranch,ParameterValue=${BRANCH}"
  "ParameterKey=Environment,ParameterValue=${ENVIRONMENT}"
  "ParameterKey=AdminCidr,ParameterValue=${ADMIN_CIDR}"
)

if [[ -n "${KEY_PAIR}" ]]; then
  PARAMS+=("ParameterKey=KeyPairName,ParameterValue=${KEY_PAIR}")
fi

echo "=== Deploying stack '${STACK_NAME}' to region '${REGION}' ==="
echo "    Instance type : ${INSTANCE_TYPE}"
echo "    Git repo      : ${GIT_REPO} (branch: ${BRANCH})"
echo "    VPC           : ${VPC_ID}"
echo "    Subnet        : ${SUBNET_ID}"
echo "    Environment   : ${ENVIRONMENT}"
echo ""

aws cloudformation deploy \
  --template-file "${TEMPLATE}" \
  --stack-name "${STACK_NAME}" \
  --parameter-overrides "${PARAMS[@]}" \
  --capabilities CAPABILITY_IAM CAPABILITY_NAMED_IAM \
  --region "${REGION}"

echo ""
echo "=== Stack outputs ==="
aws cloudformation describe-stacks \
  --stack-name "${STACK_NAME}" \
  --region "${REGION}" \
  --query "Stacks[0].Outputs" \
  --output table
