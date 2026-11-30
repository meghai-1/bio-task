# syntax=docker/dockerfile:1

FROM python:3.12-slim@sha256:aa943ce411423c7582288f18707ff66eddcbaeb510502d747a72aeb34f30d159

# opencode (the model's CLI) searches files with ripgrep and can't download it offline.
RUN apt-get update \
    && apt-get install -y --no-install-recommends ripgrep \
    && rm -rf /var/lib/apt/lists/*

# Pin all Python packages to exact versions for reproducibility.
RUN pip install --no-cache-dir \
    numpy==2.2.4 \
    pandas==2.2.3 \
    scikit-learn==1.6.1

RUN useradd --create-home agent \
    && mkdir -p /logs/artifacts /home/agent/data \
    && chown agent:agent /logs/artifacts

# Copy only agent-visible input data (never held-out labels or tests).
COPY --chmod=a=rX data/ /home/agent/data/

WORKDIR /home/agent
