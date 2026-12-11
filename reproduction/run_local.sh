#!/usr/bin/env bash
#
# Docker-free END-TO-END reproduction of CVE-2024-34359.
#
# For each version (vulnerable 0.2.71, patched 0.2.72) this:
#   1. builds a throw-away virtualenv;
#   2. downloads a real, working GGUF model from a public hub;
#   3. poisons it (poison_model.py) - only the chat_template is rewritten;
#   4. loads it with the ordinary public API and asks for a chat completion
#      (exploit_e2e.py), exactly as a victim would.
#
# Usage:  ./run_local.sh
#
set -euo pipefail
cd "$(dirname "$0")"

MODEL_URL="https://huggingface.co/ggml-org/models-moved/resolve/main/tinyllamas/stories260K.gguf"

run_case () {
  local version="$1" label="$2" patch="${3:-}"
  # venv is named after the (unique) label, so the two 0.2.71 cases
  # (VULNERABLE and PATCHED-CONTROLLED) get separate environments.
  local venv=".venv_$(echo "$label" | tr 'A-Z ' 'a-z_')"
  echo
  echo "############################################################"
  echo "#  ${label}: llama-cpp-python==${version}${patch:+  (+ one-line fix)}"
  echo "############################################################"
  python3 -m venv "$venv"
  "$venv/bin/pip" install --quiet --upgrade pip
  # Try a prebuilt CPU wheel first; fall back to building from source.
  "$venv/bin/pip" install --quiet \
      --extra-index-url https://abetlen.github.io/llama-cpp-python/whl/cpu \
      "llama-cpp-python==${version}" gguf

  # Controlled remediation: apply ONLY the upstream one-line fix in place.
  if [ "$patch" = "patch" ]; then
    "$venv/bin/python" apply_patch.py
  fi

  # A real model, straight from a public hub (downloaded once, reused).
  if [ ! -f clean-model.gguf ]; then
    echo "[*] Downloading a real model from the public hub..."
    curl -fsSL -o clean-model.gguf "${MODEL_URL}"
  fi
  # Forge the poisoned model: copy every tensor, inject the SSTI template.
  "$venv/bin/python" poison_model.py clean-model.gguf poisoned-model.gguf
  # Load it through the public API and request a completion.
  "$venv/bin/python" exploit_e2e.py
}

run_case "0.2.71" "VULNERABLE"
run_case "0.2.72" "PATCHED"
run_case "0.2.71" "PATCHED-CONTROLLED" "patch"

echo
echo "Done. Expected: VULNERABLE => RCE; PATCHED and PATCHED-CONTROLLED => NOT VULNERABLE."
