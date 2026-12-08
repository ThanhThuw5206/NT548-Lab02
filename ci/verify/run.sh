#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_RUN_ID:?Run on an ephemeral GitHub-hosted runner}"
export DOCKER_GID
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock)
export SONAR_DB_PASSWORD JENKINS_VERIFY_PASSWORD JENKINS_VERIFY_SONAR_TOKEN
SONAR_DB_PASSWORD=$(openssl rand -hex 24)
JENKINS_VERIFY_PASSWORD=$(openssl rand -hex 24)
sonar_password="Lab1!$(openssl rand -hex 20)"
JENKINS_VERIFY_SONAR_TOKEN=pending
printf '::add-mask::%s\n' "$SONAR_DB_PASSWORD" "$JENKINS_VERIFY_PASSWORD" "$sonar_password"

export JENKINS_VERIFY_GIT_URL="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}.git"
export JENKINS_VERIFY_GIT_REF="$GITHUB_REF"
export JENKINS_VERIFY_GIT_SHA="$GITHUB_SHA"

compose=(docker compose -p "nt548-ci-verify-$GITHUB_RUN_ID" -f ci/compose.yaml -f ci/verify/compose.yaml)
cleanup() {
  local result=$?
  if (( result != 0 )); then
    "${compose[@]}" logs --tail=80 || true
  fi
  "${compose[@]}" down --volumes || true
}
trap cleanup EXIT

sonar=http://127.0.0.1:9000
jenkins_job=http://127.0.0.1:8080/job/nt548-verification
"${compose[@]}" up -d sonarqube
"${compose[@]}" build jenkins

status=
for attempt in {1..100}; do
  status=$(curl -fsS "$sonar/api/system/status" 2>/dev/null | jq -r '.status' || true)
  if [[ "$status" == UP ]]; then
    break
  fi
  sleep 3
done
if [[ "$status" != UP ]]; then
  printf 'SonarQube failed to start. Last status: %s\n' "$status" >&2
  exit 1
fi

curl -fsS --user admin:admin --data login=admin --data previousPassword=admin \
  --data-urlencode "password=$sonar_password" "$sonar/api/users/change_password" >/dev/null
curl -fsS --user "admin:$sonar_password" --data project=nt548-lab02-microservices \
  --data-urlencode 'name=NT548 Lab 02 Microservices' "$sonar/api/projects/create" >/dev/null
JENKINS_VERIFY_SONAR_TOKEN=$(
  curl -fsS --user "admin:$sonar_password" --data name=jenkins-verification \
    --data type=PROJECT_ANALYSIS_TOKEN --data projectKey=nt548-lab02-microservices \
    "$sonar/api/user_tokens/generate" | jq -er '.token'
)
printf '::add-mask::%s\n' "$JENKINS_VERIFY_SONAR_TOKEN"
"${compose[@]}" up -d --no-build jenkins

jenkins_token=
for attempt in {1..45}; do
  jenkins_token=$("${compose[@]}" exec -T jenkins cat /var/jenkins_home/verification-api-token 2>/dev/null || true)
  if [[ -n "$jenkins_token" ]]; then
    break
  fi
  sleep 2
done
if [[ -z "$jenkins_token" ]]; then
  printf 'Jenkins initialization did not create an API token.\n' >&2
  exit 1
fi
printf '::add-mask::%s\n' "$jenkins_token"

curl -fsS --max-time 10 --retry 8 --retry-connrefused --retry-delay 2 \
  --user "verify:$jenkins_token" "$jenkins_job/api/json" >/dev/null
curl -fsS --max-time 10 --user "verify:$jenkins_token" --request POST "$jenkins_job/build?delay=0sec"
printf 'Jenkins accepted the build request.\n'

result=
for attempt in {1..250}; do
  result=$(curl -fsS --max-time 5 --user "verify:$jenkins_token" "$jenkins_job/lastBuild/api/json" 2>/dev/null |
    jq -r '.result // empty' || true)
  if [[ -n "$result" ]]; then
    break
  fi
  sleep 3
done
curl -fsS --max-time 20 --user "verify:$jenkins_token" "$jenkins_job/lastBuild/consoleText"
printf '\nJenkins result: %s\n' "$result"
[[ "$result" == SUCCESS ]]
