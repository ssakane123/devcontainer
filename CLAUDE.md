# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Not an application: it defines **Claude Code devcontainers** (Rocky Linux 9 + Python 3.14 + Node 24 + Claude Code + oh-my-claudecode) and the **Squid egress proxy** that restricts their network. There is no build/lint/test suite; "testing" means building the images (CI does this) or reopening the devcontainer. Comments and error messages in the configs are mostly Japanese.

## Commands

- Build the dev image locally (needs the `common` build context):
  `docker buildx build --build-context common=.devcontainer/common .devcontainer/python`
- Build the math image (same `common` context): `docker buildx build --build-context common=.devcontainer/common .devcontainer/math` (downloads the Mathlib olean cache, several GB; slow)
- Build the proxy image: `docker build .devcontainer/proxy` (its Dockerfile runs `squid -k parse` and fails on a bad `squid.conf`)
- Deploy the devcontainer files into another repo (run from that repo's root): `/path/to/this/repo/scripts/init-devcontainer.sh [--force]` (`IMAGE_VERSION` / `PROXY_IMAGE_VERSION` env override the default tag `1`)
- Reclaim Docker disk: `scripts/cleanup.sh` (prunes containers/images/builder cache/networks; destructive)

## Architecture

**Two devcontainer variants** share one image definition (`.devcontainer/python/Dockerfile`):
- `python/devcontainer.json` — single container, direct network access.
- `python-egress/` — Compose stack: `dev` sits only on an `internal: true` network and reaches the internet solely through the `proxy` (Squid) service via `HTTP(S)_PROXY`. `dev` waits on the proxy healthcheck.

**Math variant** (`.devcontainer/math/` + `math-egress/`, image `devcontainer-math`, same `IMAGE_VERSION` as python): a sibling of the python image for math research. `math/Dockerfile` bakes, right after `install-base.sh` and before Node/OMC/Claude Code (so their bumps don't rebuild the multi-GB layers): Lean via elan + Mathlib at `/opt/lean/scratch` (`install-lean.sh`, `ARG MATHLIB_REV` in `math/Dockerfile`, auto-bumped to the latest mathlib4 release tag by `update-pins.yml` (`pin: mathlib`); toolchain follows Mathlib's `lean-toolchain`; check a file with `cd /opt/lean/scratch && lake env lean <file>`; `/opt/lean` is owned by `vscode`), and LaTeX (LuaLaTeX + luatexja + IPAex, default engine via `.latexmkrc`). No Python numerics are baked in (projects `pip install` what they need). `math/texmf/` is copied into texmf-local to fill gaps in Rocky 9 TeX Live (`everysel`, and `luatexja.cfg` which switches the default font to IPAex — without it luatexja stops at `lltjdefs.sty`). The Dockerfile's smoke `lualatex` compile fails the build if those break. Nothing in the image depends on the VS Code Dev Containers extension: devcontainers are started with the `devcontainer` CLI, which ignores `customizations.vscode`, so no editor extensions are baked in (LaTeX builds use `latexmk` + `.latexmkrc`, Lean uses `lake`/`lean`). The templates are language-neutral, so `init-devcontainer.sh --lang math` works as is. Egress: the baked `/opt/lean/scratch` needs no network; a repo that runs `lake update`/`lake exe cache get` or `elan toolchain install` at runtime must add the needed domains (e.g. the Mathlib cache host) to its own `allowlist.local.txt` — they are intentionally not in the shared `allowlist.txt`.

**`.devcontainer/common/`** holds everything shared and is injected into the Dockerfile as the named build context `common` (`COPY --from=common ...`). It is set via `--build-context` in `devcontainer.json`, `additional_contexts` in `compose.yaml`, and `build-contexts` in CI — keep all three in sync if you rename it.
- `install-*.sh` pin tool versions (`CLAUDE_CODE_VERSION`, `OMC_VERSION`, `NODE_MAJOR`); version bumps are done by editing these (`CLAUDE_CODE_VERSION` / `OMC_VERSION` are also bumped automatically by `.github/workflows/update-pins.yml` via pin-updater, which only understands plain `${NAME}` references — don't add `$(...)`, backticks or `${NAME:-x}` to those two scripts; the same lexer scans the whole of `python/Dockerfile` and `math/Dockerfile` for the `ARG NODE_MAJOR` / `ARG MATHLIB_REV` pins, so those Dockerfiles must stay free of `$(...)`, backticks and `${X:-y}` too — which is why `install-lean.sh` takes `MATHLIB_REV` from the Dockerfile ARG rather than defining it). `ARG NODE_MAJOR` in `python/Dockerfile` and `math/Dockerfile` (two `update-pins.yml` entries) is likewise bumped to the latest Node.js LTS major (the build fails if Rocky's AppStream lacks that module stream). `install-claude-code.sh` fails the build if the installed version differs from the pin.
- `managed-settings.json` → `/etc/claude-code/managed-settings.json` (enforced policy: model, permission allow/ask/deny, `git push` denied, managed-only hooks/MCP). `settings.json` → `/etc/claude-code-defaults/settings.json`, symlinked to `~/.claude/settings.json` by `post-create.sh`. Change the model in **both** files (recent commits did exactly this).
- `post-create.sh` runs `omc setup` with `omc-bind-mount-rename-shim.js` preloaded; the shim falls back to in-place writes when atomic renames hit EBUSY/EXDEV on the bind-mounted `~/.claude/CLAUDE.md`. Add other per-file bind-mount targets to its `BIND_MOUNT_TARGETS` set.
- `claudex` wraps `claude` and requires the CLIProxyAPI client key bind-mounted from the host.

**`.devcontainer/templates/{direct,egress}/`** holds the copies of `python/devcontainer.json` (→ `direct/`) and `python-egress/{devcontainer.json,compose.yaml}` (→ `egress/`) that `scripts/init-devcontainer.sh [--lang <lang>] [--force]` renders into other repos as `.devcontainer/direct/` and `.devcontainer/egress/`. The templates are language-neutral: `--lang` (default `python`) only fills `@@LANG@@`, i.e. the image `devcontainer-<lang>` (not checked for existence); give a language its own template dir only if its settings diverge. `build:` is replaced by the CI-built `ghcr.io/ssakane123/devcontainer-{@@LANG@@,proxy}:<version>` images and `@@LANG@@` / `@@PROJECT_NAME@@` / `@@WORKSPACE_FOLDER@@` / `@@IMAGE_VERSION@@` / `@@PROXY_IMAGE_VERSION@@` are substituted. They are hand-maintained duplicates — when you change the real `devcontainer.json` / `compose.yaml`, mirror the change into the templates. `--force` replaces those three files but never an existing `egress/allowlist.local.txt` in the target repo (`templates/egress/allowlist.local.txt` is also bind-mounted by this repo's own compose.yaml).

**Host dependencies**: both variants bind-mount files from the host's `~/.claude/` (`CLAUDE.md`, `.mcp.json`, `cliproxyapi/cliproxy-client-key`) and `~/.config/git/ignore` and `~/.gitconfig` (git identity: `user.name`/`user.email` come from the host's `~/.gitconfig`, so nothing personal is committed here; the file must exist on the host); the compose file uses `${HOME:?}` so it fails if any is unset. The `claude-code-config` and `claude-code-npm-cache` named volumes persist state across rebuilds.

**Egress proxy** (`.devcontainer/proxy/`): `squid.conf` allows CONNECT on 443 only to exact FQDNs in `allowlist.txt` (shared) plus `allowlist.local.txt` (per-repo; `templates/egress/allowlist.local.txt` is bind-mounted over the image default). Gotchas:
- Local allowlist entries must be exact FQDNs — no leading dot, scheme, port, or IP.
- The compose healthcheck requires the deny page to contain `X-DEVCONTAINER-EGRESS-DENIED` (in `ERR_DEVCONTAINER_EGRESS`); the proxy Dockerfile fails the build if it is removed.
- `pid_filename none` in `squid.conf` must stay or the devcontainer won't open.
- Plain HTTP is allowed only to `host.docker.internal:18317` (Claudex/CLIProxyAPI).
- Never put real allowlist entries in `allowlist.local.default.txt`.

## CI / image versioning

`.github/workflows/devcontainer-images.yml` builds only changed images (path filters) on linux/arm64 and pushes to `ghcr.io/<owner>/devcontainer-<name>:<version>` on `main`; PRs build without pushing. Tags come from integer-only version files: `IMAGE_VERSION` (python image) and `PROXY_IMAGE_VERSION` (proxy) — bump the number for breaking changes. The `python` filter also triggers on any change under `common/`. Adding a new image requires editing the filters, `changes.outputs`, and copying a job, as described in the workflow header comment. Base images (`ghcr.io/ssakane123/python`, `rocky9`) are arm64-only and live in other repos.
