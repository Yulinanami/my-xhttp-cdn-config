# ==================================================
# Xray REALITY 服务端
# ==================================================

XRAY_CONF="/usr/local/etc/xray/config.json"
DUAL_IP_STATE_FILE="/etc/xhttp-cdn/dual-ip-domains"

# 所有配置和订阅先在临时目录生成，校验通过后再按顺序替换。
WORK=$(mktemp -d)
FILES=()
APPLIED=0

cleanup() {
  local target_file

  if (( APPLIED )); then
    warn "更新失败，恢复原配置和订阅" >&2
    for target_file in "${FILES[@]:0:APPLIED}"; do
      mv -f "$WORK/original/${target_file##*/}" "$target_file" || {
        warn "恢复失败，原文件保存在 $WORK/original" >&2
        return 1
      }
    done
    service_restart xray || warn "已恢复原文件，Xray 重启失败" >&2
  fi
  rm -rf -- "$WORK"
}

trap cleanup EXIT
trap 'exit 1' INT TERM HUP
mkdir "$WORK/original"

stage_files() {
  local target_file

  for target_file in "$@"; do
    [[ -f "$target_file" && ! -L "$target_file" ]] ||
      error "缺少主脚本生成的文件或文件为符号链接: ${target_file##*/}"
  done
  cp -p "$@" "$WORK/original/"
  cp -p "$@" "$WORK/"
  FILES+=("$@")
}

apply_config() {
  local target_file

  for target_file in "${FILES[@]}"; do
    APPLIED=$((APPLIED + 1))
    mv -f "$WORK/${target_file##*/}" "$target_file"
    if [[ "$target_file" == "$XRAY_CONF" ]]; then
      service_restart xray
      timeout 5 bash -c 'until : 2>/dev/null >/dev/tcp/127.0.0.1/443; do sleep 0.1; done' ||
        error "等待 Xray 监听 127.0.0.1:443 超时（5 秒）"
    fi
  done
}

stage_files "$XRAY_CONF"

# 双 IP 节点仍在使用旧主 SNI 时，保留该域名。
KEEP_OLD_SNI=0
if grep -Fxq "$OLD_SNI" "$DUAL_IP_STATE_FILE" 2>/dev/null; then
  KEEP_OLD_SNI=1
fi

awk -v old="\"$OLD_SNI\"" -v new="\"$NEW_SNI\"" -v keep="$KEEP_OLD_SNI" '
  /"serverNames"[[:space:]]*:/ { in_names = 1 }
  in_names && index($0, new) { duplicate = 1 }
  in_names && (pos = index($0, old)) {
    $0 = substr($0, 1, pos - 1) new (keep ? ", " old : "") substr($0, pos + length(old))
    changed++
  }
  in_names && /\]/ { in_names = 0 }
  { print }

  END { if (changed != 1 || duplicate) exit 1 }
' "$XRAY_CONF" > "$WORK/config.json" || error "主 SNI 与 Xray 不一致，或新 SNI 已在 serverNames 中"

xray run -test -config "$WORK/config.json"
