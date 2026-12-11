# Reproduction — CVE-2024-34359 ("Llama Drama")

SSTI → RCE in `llama-cpp-python`: a poisoned GGUF model whose
`tokenizer.chat_template` carries a Jinja2 payload runs an OS command the moment
the victim loads the model and asks one question.

The same attack chain is run against three environments:

| Environment | Version | Expected result |
|---|---|---|
| `vulnerable` | 0.2.71 | `id` runs → **RESULT: VULNERABLE** |
| `patched` | 0.2.72 (official) | `SecurityError` → **NOT VULNERABLE** |
| `patched-controlled` | 0.2.71 + one-line fix | `SecurityError` → **NOT VULNERABLE** |

`patched-controlled` applies **only** the upstream one-line fix (`apply_patch.py`)
to the vulnerable 0.2.71, isolating that single line as the cause of the fix.

Proof is a marker file: the payload writes `id` output to
`/tmp/pwned_by_CVE-2024-34359`. Its presence == arbitrary code executed.

## Run

**Docker (recommended):**

```bash
cd reproduction
docker compose up --build
```

Each build downloads a real model and poisons only its `chat_template`, then
loads it via the public `Llama` API. Look at the final `RESULT:` line of each
container. Run one alone with `docker compose up --build <service>`.

**Without Docker:**

```bash
cd reproduction
./run_local.sh      # three virtualenvs, same three scenarios
```

## Files

| File | Purpose |
|---|---|
| `Dockerfile` / `docker-compose.yml` | Build & run the three containers (`LLAMA_VERSION`, `APPLY_PATCH`). |
| `poison_model.py` | Poison a real GGUF: copy every tensor, inject the SSTI `chat_template`. |
| `exploit_e2e.py` | End-to-end PoC: load the poisoned model and trigger the payload. |
| `apply_patch.py` | Apply only the upstream one-line fix to the installed library. |
| `run_local.sh` | Docker-free run of all three scenarios. |
| `exploit.py` | Minimal PoC driving `Jinja2ChatFormatter` directly. |
| `make_malicious_gguf.py` | Illustrative: forge a minimal poisoned `.gguf`. |

## Cleanup

```bash
docker compose down --rmi local
rm -f /tmp/pwned_by_CVE-2024-34359 clean-model.gguf poisoned-model.gguf
rm -rf .venv_*
```
