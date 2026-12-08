FROM docker:28-cli AS docker_cli
FROM sonarsource/sonar-scanner-cli:12.5.0.4351_8.5.0 AS sonar_cli
FROM jenkins/jenkins:lts-jdk21

USER root
ARG TARGETARCH
ARG KIND_VERSION=v0.31.0
ARG KUBECTL_VERSION=v1.35.0

RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 python3-venv \
    && rm -rf /var/lib/apt/lists/*

COPY --from=docker_cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker_cli /usr/local/libexec/docker/cli-plugins/ /usr/local/libexec/docker/cli-plugins/
COPY --from=sonar_cli /opt/sonar-scanner/ /opt/sonar-scanner/
ENV PATH="/opt/sonar-scanner/bin:${PATH}"

RUN set -eux; \
    work_dir="$(mktemp -d)"; \
    cd "$work_dir"; \
    kind_binary="kind-linux-${TARGETARCH}"; \
    kind_url="https://github.com/kubernetes-sigs/kind/releases/download/${KIND_VERSION}"; \
    curl -fsSLO "$kind_url/$kind_binary"; \
    curl -fsSLO "$kind_url/$kind_binary.sha256sum"; \
    sha256sum --check "$kind_binary.sha256sum"; \
    install -m 0755 "$kind_binary" /usr/local/bin/kind; \
    kubectl_url="https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/${TARGETARCH}"; \
    curl -fsSLO "$kubectl_url/kubectl"; \
    curl -fsSLO "$kubectl_url/kubectl.sha256"; \
    printf '%s  kubectl\n' "$(cat kubectl.sha256)" | sha256sum --check; \
    install -m 0755 kubectl /usr/local/bin/kubectl; \
    cd /; \
    rm -rf -- "$work_dir"

USER jenkins
RUN jenkins-plugin-cli --plugins workflow-aggregator git credentials-binding
