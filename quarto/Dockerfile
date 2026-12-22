# What the Quarto build needs, the same on every computer.
FROM ubuntu:24.04
RUN apt-get update -q && DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends \
    ca-certificates curl git build-essential clang llvm pkg-config libssl-dev python3 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain 1.99.1 --target wasm32-unknown-unknown
ENV PATH=/root/.cargo/bin:$PATH
RUN cargo install wasm-bindgen-cli --version 0.2.114 --locked
COPY build.sh q2-text-provenance.patch /quarto/
ENTRYPOINT ["bash", "/quarto/build.sh"]
