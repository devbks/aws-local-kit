# syntax=docker/dockerfile:1

FROM public.ecr.aws/amazonlinux/amazonlinux:2023-minimal

ARG EMULATOR_BASE_URL=https://downloads.aws.com/aws-emulator/packages/aws-emulator/LTS/latest
ARG EMULATOR_UID=1000

# curl stays in the final image: the compose healthcheck runs it inside this container.
RUN microdnf install -y --setopt=install_weak_deps=0 curl-minimal ca-certificates \
    && microdnf clean all

# Download the RPM matching the build architecture and install it.
RUN case "$(uname -m)" in \
      x86_64|aarch64) arch="$(uname -m)" ;; \
      *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;; \
    esac \
    && curl --fail --location --retry 3 \
         "${EMULATOR_BASE_URL}/aws-emulator-${arch}.rpm" \
         --output /tmp/aws-emulator.rpm \
    && rpm -i /tmp/aws-emulator.rpm \
    && rm -f /tmp/aws-emulator.rpm

# Writable home for the emulator's port-scoped credentials and CA artifacts.
RUN mkdir -p /home/emulator/.aws/emulator \
    && chown -R "${EMULATOR_UID}:${EMULATOR_UID}" /home/emulator

ENV HOME=/home/emulator \
    EMULATOR_BIND_ADDRESS=0.0.0.0

USER ${EMULATOR_UID}

ENTRYPOINT ["aws-emulator"]
