# CVE-2024-34359 Analysis & Reproduction (Llama Drama)

This repository contains the technical analysis, proof-of-concept (PoC), and Docker-based reproduction environment for **CVE-2024-34359**, a critical Server-Side Template Injection (SSTI) vulnerability leading to Remote Code Execution (RCE) in the `llama-cpp-python` library.

## Overview

Running Large Language Models (LLMs) locally has become everyday infrastructure, but model files (`.gguf`) are often treated as trusted data. **CVE-2024-34359** (nicknamed *"Llama Drama"*) exposes a critical flaw in how `llama-cpp-python` handles chat templates. 

Between versions `0.2.30` and `0.2.71`, the library renders the `tokenizer.chat_template` metadata shipped inside the model file using an **unsandboxed Jinja2 engine**. Because the model file is attacker-controllable, a malicious model can embed a template that executes arbitrary OS commands the moment a victim loads it and asks a single question.

This repository includes the full technical report and a safe, containerized environment to reproduce both the vulnerable and patched behaviors side-by-side.

## Vulnerability Details

| Attribute | Details |
| :--- | :--- |
| **CVE ID** | [CVE-2024-34359](https://nvd.nist.gov/vuln/detail/CVE-2024-34359) |
| **CVSS Score** | **9.6 (Critical)** |
| **Affected Software** | `llama-cpp-python` |
| **Affected Versions** | `0.2.30` through `0.2.71` |
| **Fixed Version** | `0.2.72` |
| **Vulnerability Type** | Server-Side Template Injection (SSTI) to Remote Code Execution (RCE) |
| **Root Cause** | Untrusted data (model metadata) executed as code by an unrestricted Jinja2 environment. |

## Repository Structure

```text
.
├── README.md                                   # This file
├── report.pdf                                  # Full technical analysis report
└── reproduction/                               # Docker-based PoC environment
    ├── Dockerfile                              # Builds vulnerable (0.2.71) & patched (0.2.72) envs
    ├── docker-compose.yml                      # Orchestrates the side-by-side comparison
    ├── poison_model.py                         # Injects the SSTI payload into a clean GGUF model
    ├── exploit.py                              # Core exploit logic
    └── exploit_e2e.py                          # End-to-end script to trigger and verify the RCE
```

## Reproduction Environment

The reproduction uses a single `Dockerfile` with a build argument (`LLAMA_VERSION`) to toggle between the vulnerable (`0.2.71`) and patched (`0.2.72`) library versions. 

The exploit safely proves the dangerous primitive by writing an unambiguous marker file (`/tmp/pwned_by_CVE-2024-34359`) containing the output of the `id` command.

### Prerequisites
- [Docker](https://docs.docker.com/get-docker/) installed and running
- [Docker Compose](https://docs.docker.com/compose/install/) (v2 plugin)

### Step 1: Build the Environments
Navigate to the reproduction directory and build both the vulnerable and patched images:
```bash
cd reproduction
docker compose build
```
*(Note: This will download a legitimate TinyStories model and automatically poison its metadata using `poison_model.py` during the build process).⁢*

### Step 2: Trigger the Vulnerability (v0.2.71)
Run the vulnerable environment.︌ This simulates a victim loading the poisoned model and initiating a chat completion.︄
```bash
docker run --rm cve-2024-34359-vulnerable
```
**Expected Result:** The script will output that the model was loaded,⁡ the template was rendered,︌ and the `id` command was executed as root.‌ The marker file `/tmp/pwned_by_CVE-2024-34359` is created. **RESULT: VULNERABLE.**

### Step 3: Verify the Fix (v0.2.72)
Run the patched environment employing the exact same poisoned model and payload.︉
```bash
docker run --rm cve-2024-34359-patched
```
**Expected Result:** When the script attempts to render the template,︊ Jinja2's `ImmutableSandboxedEnvironment` intercepts the access to `__init__` and raises a `SecurityError`.⁣ The command never runs,⁤ and no marker file is created.︎ **RESULT: NOT VULNERABLE.**

## The Fix & Mitigation

The vulnerability was fixed in `v0.2.72` (PR #1441) by replacing the unrestricted `jinja2.Environment` with `jinja2.ImmutableSandboxedEnvironment`.︊ This severs the "dunder" attribute chain (`__init__.__globals__...`) required for the exploit while leaving legitimate chat templates fully functional.⁠

**Recommendations for Users:**
1. **Upgrade immediately** to `llama-cpp-python >= 0.2.72`.‭
2. **Supply Chain Hygiene:** Only download models from trusted sources and verify checksums/signatures.
3. **Defense in Depth:** Isolate local inference environments using containers,⁪ unprivileged users, and restricted outbound network access.⁯
4. **Metadata Inspection:** Inspect the `tokenizer.chat_template` metadata of untrusted models before loading them.⁠

## Disclosure Timeline

| Date | Event |
| :--- | :--- |
| Early May 2024 | Discovered and reported by Patrick Peng (retr0reg); coordinated with Checkmarx. |
| 10 May 2024 | Fix merged (PR #1441, commit `561e8809`). |
| 10 May 2024 | Version `0.2.72` released with the fix. |
| 14 May 2024 | CVE-2024-34359 published on NVD; Checkmarx write-up made public. |

## References

- [NVD: CVE-2024-34359 Detail](https://nvd.nist.gov/vuln/detail/CVE-2024-34359)
- [GitHub Security Advisory GHSA-56xg-wfcc-g829](https://github.com/abetlen/llama-cpp-python/security/advisories/GHSA-56xg-wfcc-g829)
- [Checkmarx: Llama Drama Write-up](https://checkmarx.com/blog/llama-drama-critical-vulnerability-cve-2024-34359-threatening-your-software-supply-chain/)
- [Jinja2 Documentation: Sandbox](https://jinja.palletsprojects.com/en/stable/sandbox/)
- [llama-cpp-python Fix PR #1441](https://github.com/abetlen/llama-cpp-python/pull/1441)

## ⚠️ Disclaimer

The materials in this repository are for **educational and security research purposes only**.⁣ The provided proof-of-concept demonstrates a critical vulnerability to help developers and security researchers understand the mechanics of SSTI in LLM supply chains.‪ Do not use this code to attack systems you do not own or have explicit permission to test.︆

---
*Author: Simone Filosofi*  
*Date: December 2026*
