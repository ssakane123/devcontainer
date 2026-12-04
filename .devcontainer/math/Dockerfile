FROM ghcr.io/ssakane123/python:3.14

ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=${USER_UID}

# 重いレイヤ (Lean/Mathlib, LaTeX) を先に置く。Node や common/ の変更で再ビルドしないため。
# 手前に置くのは install-base.sh (ユーザー作成が必要) だけ。

# Install base dependencies
COPY --from=common install-base.sh /tmp/install-base.sh
RUN USERNAME=${USERNAME} USER_UID=${USER_UID} USER_GID=${USER_GID} \
        bash /tmp/install-base.sh \
 && rm -f /tmp/install-base.sh

# 数値計算 (Python)。gcc/zstd は Lean のリンクと Mathlib キャッシュの展開に使う
RUN dnf install -y --setopt=install_weak_deps=False gcc zstd \
 && dnf clean all \
 && rm -rf /var/cache/dnf
ENV VIRTUAL_ENV=/opt/venv
ENV PATH=/opt/venv/bin:${PATH}
COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/venv \
 && /opt/venv/bin/pip install --no-cache-dir -r /tmp/requirements.txt \
 && chown -R ${USERNAME}:${USERNAME} /opt/venv \
 && rm -f /tmp/requirements.txt

# Lean 4 + Mathlib (ビルド済み)
ENV ELAN_HOME=/opt/lean/elan
ENV PATH=/opt/lean/elan/bin:${PATH}
COPY install-lean.sh /tmp/install-lean.sh
RUN USERNAME=${USERNAME} bash /tmp/install-lean.sh \
 && rm -f /tmp/install-lean.sh

# LaTeX (LuaLaTeX + luatexja + IPAex)。texmf/ は Rocky 9 / EPEL 9 に無い・足りないものの補い:
#   everysel   : パッケージが無い
#   luatexja.cfg: 既定フォント (原ノ味) のパッケージが無く、無いと luatexja が lltjdefs.sty で止まる
RUN dnf install -y --setopt=install_weak_deps=False --enablerepo=epel \
        texlive-latex \
        texlive-luatex \
        texlive-luatexja \
        texlive-ipaex \
        latexmk \
        texlive-collection-fontsrecommended \
        texlive-collection-latexrecommended \
        texlive-uptex \
        texlive-ctablestack \
 && dnf clean all \
 && rm -rf /var/cache/dnf
COPY texmf/ /tmp/texmf/
RUN mkdir -p /usr/share/texlive/texmf-local \
 && cp -R /tmp/texmf/. /usr/share/texlive/texmf-local/ \
 && chmod -R a+rX /usr/share/texlive/texmf-local \
 && rm -rf /tmp/texmf \
 && mktexlsr \
 && tex_tmp="$(mktemp -d)" \
 && printf '%s\n' \
        '\documentclass{article}' \
        '\usepackage{amsmath,amsthm,mathtools,hyperref}' \
        '\usepackage{luatexja}' \
        '\usepackage[ipaex]{luatexja-preset}' \
        '\begin{document}' \
        '日本語の組版を確認します。$\int_0^1 x\,dx = \tfrac12$' \
        '\end{document}' \
        > "${tex_tmp}/smoke.tex" \
 && lualatex -interaction=nonstopmode -halt-on-error -file-line-error \
        -output-directory="${tex_tmp}" "${tex_tmp}/smoke.tex" \
 && test -s "${tex_tmp}/smoke.pdf" \
 && rm -rf "${tex_tmp}" /root/.texlive*

# Install Node.js
ARG NODE_MAJOR=26
ENV NPM_CONFIG_PREFIX=/usr
COPY --from=common install-node.sh /tmp/install-node.sh
RUN bash /tmp/install-node.sh

# Install OMC (oh-my-claude-sisyphus)
COPY --from=common install-omc.sh /tmp/install-omc.sh
RUN bash /tmp/install-omc.sh

USER ${USERNAME}
ENV HOME=/home/${USERNAME}
ENV PATH=/home/${USERNAME}/.local/bin:${PATH}
WORKDIR ${HOME}

# Install Claude Code CLI
COPY --from=common install-claude-code.sh /tmp/install-claude-code.sh
RUN bash /tmp/install-claude-code.sh

COPY --chown=${USERNAME}:${USERNAME} .latexmkrc /home/${USERNAME}/.latexmkrc

USER root
RUN install -d -m 755 /etc/claude-code /etc/claude-code-defaults /usr/local/share/devcontainer /usr/local/bin
COPY --from=common .zshrc /home/${USERNAME}/.zshrc
COPY --from=common post-create.sh /usr/local/share/devcontainer/post-create.sh
COPY --from=common omc-bind-mount-rename-shim.js /usr/local/share/devcontainer/omc-bind-mount-rename-shim.js
COPY --from=common settings.json /etc/claude-code-defaults/settings.json
COPY --chmod=0644 --from=common managed-settings.json /etc/claude-code/managed-settings.json
COPY --chmod=0755 --from=common notify-hook.sh /usr/local/share/devcontainer/notify-hook.sh
COPY --chmod=0755 --from=common claudex /usr/local/bin/claudex
RUN chown ${USERNAME}:${USERNAME} /home/${USERNAME}/.zshrc \
 && chmod +x /usr/local/share/devcontainer/post-create.sh

USER ${USERNAME}
