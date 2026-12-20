#!/usr/bin/env bash
# Installs the command-line tools that come from language package managers
# (go install, cargo install, npm -g, uv tool). Works on macOS and Linux.
# Run with: dot dev      A tool that fails to install is reported and skipped.
set -u

failed=()
try() { echo "==> $*"; "$@" || failed+=("$*"); }

if command -v rustup >/dev/null 2>&1; then
  rustup toolchain list 2>/dev/null | grep -q . || try rustup default stable
  try rustup toolchain install nightly --profile minimal
fi

if command -v go >/dev/null 2>&1; then
  for pkg in \
    github.com/rhysd/actionlint/cmd/actionlint \
    github.com/googleapis/api-linter/v2/cmd/api-linter \
    github.com/the-protobuf-project/buffers/plugin/cmd/buffers \
    capnproto.org/go/capnp/v3/capnpc-go \
    github.com/spf13/cobra-cli \
    github.com/google/gnostic \
    golang.org/x/tools/cmd/goimports \
    github.com/golangci/golangci-lint/v2/cmd/golangci-lint \
    golang.org/x/tools/gopls \
    github.com/the-protobuf-project/codemode/plugin/cmd/protoc-gen-codemode \
    google.golang.org/grpc/cmd/protoc-gen-go-grpc \
    github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-grpc-gateway \
    github.com/the-protobuf-project/http/plugin/cmd/protoc-gen-http \
    github.com/the-protobuf-project/sdk/plugin/cmd/protoc-gen-sdk \
    github.com/the-protobuf-project/service/plugin/cmd/protoc-gen-service \
    github.com/bufbuild/protovalidate/tools/protovalidate-conformance \
  ; do try go install "$pkg@latest"; done
fi

if command -v cargo >/dev/null 2>&1; then
  for crate in capnpc cargo-audit cargo-clean-all cargo-deny cargo-edit cargo-fuzz cargo-progenitor cbindgen protoc-gen-prost protoc-gen-prost-crate protoc-gen-prost-serde protoc-gen-tonic; do
    try cargo install --locked "$crate"
  done
fi

if command -v npm >/dev/null 2>&1; then
  # Global npm packages go in ~/.local so they survive Node upgrades.
  npm config set prefix "$HOME/.local"
  try npm install -g neonctl @redocly/cli @vscode/vsce cf fern-api mint neon openapi-merge-cli openapi-merge
fi

if command -v uv >/dev/null 2>&1; then
  try uv tool install gapic-generator --with pypandoc-binary
fi

if [ ${#failed[@]} -gt 0 ]; then
  echo
  echo "These did not install (private repos need 'dot ssh' first):"
  printf '  %s\n' "${failed[@]}"
fi
