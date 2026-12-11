# End-to-end reproduction environment for CVE-2024-34359
# (llama-cpp-python SSTI -> RCE).
#
# The same Dockerfile builds both the VULNERABLE and the PATCHED image; the
# only difference is the llama-cpp-python version, passed as a build argument.
#
# The image performs the FULL, realistic attack chain at build time:
#   1. download a real, working GGUF model from a public hub;
#   2. poison it (copy every tensor, inject the SSTI chat_template);
# and at run time loads the poisoned model through the library's public API
# (Llama().create_chat_completion()) - exactly what a victim does.
FROM python:3.11-slim

# Which version of the library to install.
#   0.2.71 -> vulnerable   |   0.2.72 -> patched (official release)
ARG LLAMA_VERSION=0.2.71

# Controlled remediation: when set to 1, install the *vulnerable* version and
# apply ONLY the upstream one-line fix in place (apply_patch.py). This isolates
# the single variable responsible for the fix, holding everything else equal.
ARG APPLY_PATCH=0

# A real, fully working ~260K-parameter TinyStories model. It loads and
# generates text like any other model; we only rewrite its chat_template.
ARG MODEL_URL=https://huggingface.co/ggml-org/models-moved/resolve/main/tinyllamas/stories260K.gguf

# Build tools: llama-cpp-python compiles a small C/C++ backend from source
# when no prebuilt wheel matches the platform. curl fetches the model.
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# The extra CPU wheel index is tried first (prebuilt wheel on amd64); on other
# architectures pip falls back to building from source with the tools above.
RUN pip install --no-cache-dir \
        --extra-index-url https://abetlen.github.io/llama-cpp-python/whl/cpu \
        "llama-cpp-python==${LLAMA_VERSION}" gguf

# Step 1: the victim-facing "clean" model, straight from a public model hub.
RUN curl -fsSL -o clean-model.gguf "${MODEL_URL}"

COPY poison_model.py exploit.py exploit_e2e.py apply_patch.py ./

# Optional controlled remediation: apply ONLY the upstream one-line fix to the
# installed vulnerable library, changing nothing else.
RUN if [ "$APPLY_PATCH" = "1" ]; then python apply_patch.py; fi

# Step 2: forge the poisoned model - every tensor copied verbatim, only the
# tokenizer.chat_template metadata rewritten to carry the SSTI payload.
RUN python poison_model.py clean-model.gguf poisoned-model.gguf

# Run time: load the poisoned model with the ordinary public API and ask for
# a chat completion. On 0.2.71 this achieves RCE; on 0.2.72 it is blocked.
CMD ["python", "exploit_e2e.py"]
