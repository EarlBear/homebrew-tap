# Backlog

Open tasks, one line each: `- [ ] <task>`. A PR that closes one removes its line and says what changed.

- [ ] Secret-scan hardening left by the Dec 15 review (PR #12): `.githooks/repo-setup-guard.sh` (line 53) still suggests a hook running `gitleaks protect --staged` without `--redact`. `.gitignore` does not yet list the other private-key names (`id_ecdsa_sk`, `id_ed25519_sk`, `*.jks`, `*.keystore`). gitleaks still blocks the secret in each case. Done when each is fixed or closed with a reason.
