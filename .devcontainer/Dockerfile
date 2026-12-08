FROM mcr.microsoft.com/devcontainers/python:1-3.12-bookworm

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential bzip2 ca-certificates curl git gpg ninja-build patch pkg-config \
    libglib2.0-dev libpixman-1-dev zlib1g-dev libgtk-3-dev libslirp-dev libfdt-dev \
    python3-venv python3-dev mtools && \
    rm -rf /var/lib/apt/lists/*
