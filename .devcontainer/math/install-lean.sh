#!/bin/bash
# elan + Lean + Mathlib をイメージに焼き込む (起動のたびに数 GB を取得しないため)。
# Mathlib の rev は Dockerfile の ARG MATHLIB_REV (update-pins.yml が自動更新)。toolchain は Mathlib の lean-toolchain に従う。
set -euo pipefail

: "${USERNAME:?must be set by the Dockerfile}"

: "${MATHLIB_REV:?must be set by the Dockerfile}"

export ELAN_HOME=/opt/lean/elan
LEAN_SCRATCH=/opt/lean/scratch

install -d -m 755 "${LEAN_SCRATCH}"

curl -fsSL https://elan.lean-lang.org/elan-init.sh | sh -s -- -y \
    --default-toolchain none --no-modify-path
export PATH="${ELAN_HOME}/bin:${PATH}"

TOOLCHAIN="$(curl -fsSL \
    "https://raw.githubusercontent.com/leanprover-community/mathlib4/${MATHLIB_REV}/lean-toolchain" \
    | tr -d '[:space:]')"
elan toolchain install "${TOOLCHAIN}"
elan default "${TOOLCHAIN}"

# Mathlib を依存に持つ空のプロジェクト。`cd /opt/lean/scratch && lake env lean <file>` で
# ビルド済み Mathlib に対して任意のファイルを検査できる。
printf '%s\n' "${TOOLCHAIN}" > "${LEAN_SCRATCH}/lean-toolchain"
cat > "${LEAN_SCRATCH}/lakefile.toml" <<TOML
name = "scratch"
defaultTargets = ["Scratch"]

[[require]]
name = "mathlib"
git = "https://github.com/leanprover-community/mathlib4.git"
rev = "${MATHLIB_REV}"

[[lean_lib]]
name = "Scratch"
TOML
printf 'import Mathlib\n' > "${LEAN_SCRATCH}/Scratch.lean"

# lake が呼ぶ curl は CA を既定の場所から読めず、キャッシュ取得が全件
# `OpenSSL ... STORE routines::unregistered scheme` (curl exit 35) で失敗するため、CA バンドルを明示する
export CURL_CA_BUNDLE=/etc/pki/tls/certs/ca-bundle.crt
export SSL_CERT_FILE="${CURL_CA_BUNDLE}"

cd "${LEAN_SCRATCH}"
lake update
# 依存 (batteries 等) が Mathlib 自身のマニフェストとずれると、取得した olean が使えず数時間の再ビルドになる。
# 該当する場合はここで止める
diff <(jq -r '.packages[] | "\(.name) \(.rev)"' .lake/packages/mathlib/lake-manifest.json | sort) \
     <(jq -r '.packages[] | select(.name != "mathlib") | "\(.name) \(.rev)"' lake-manifest.json | sort)
lake exe cache get  # ビルド済み .olean を取得 (数時間かかる自前ビルドの代わり)
lake build
lean --version

# 取得キャッシュ (.ltar) は数 GB。同じ RUN 内で消さないとレイヤに残る
rm -rf "${HOME:-/root}/.cache/mathlib" "${LEAN_SCRATCH}/.cache"

# 実行ユーザーが toolchain の追加や scratch への書き込み (lake のトレース更新) をできるようにする
chown -R "${USERNAME}:${USERNAME}" /opt/lean
