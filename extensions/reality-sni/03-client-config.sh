# ==================================================
# 更新客户端 REALITY 节点
# ==================================================

stage_files "$V2RAYN_FILE" "$MIHOMO_FULL_FILE" "$MIHOMO_NODES_FILE"

# 只修改主连接和 extra 中的 REALITY 下行，保留其余 URI 编码。
REALITY_SETTINGS_ENC=$(rawurlencode '"realitySettings"')
SERVER_NAME_ENC=$(rawurlencode '"serverName":"')

awk -v old="$OLD_SNI" -v new="$NEW_SNI" \
    -v reality_settings="$REALITY_SETTINGS_ENC" \
    -v server_name="$SERVER_NAME_ENC" \
    -v quote="$(rawurlencode '"')" '
  function replace_sni(prefix, suffix,    pos) {
    pos = index($0, prefix old suffix)
    if (!pos) return 0
    pos += length(prefix)
    $0 = substr($0, 1, pos - 1) new substr($0, pos + length(old))
    return 1
  }

  /^vless:\/\// && !/#.*IPv[46]/ {
    up += replace_sni("&security=reality&sni=", "&")
    if (index($0, reality_settings)) {
      down += replace_sni(server_name, quote)
    }
  }
  { print }

  END { if (up != 3 || down != 1) exit 1 }
' "$V2RAYN_FILE" > "$WORK/client-config.txt" || error "VLESS 节点与主 SNI 不一致"

update_mihomo_file() {
  local source_file="$1"
  local tmp_file="$WORK/${source_file##*/}"

  # 按缩进匹配同一层的 servername 和 reality-opts，跳过双 IP 节点。
  awk -v old="$OLD_SNI" -v new="$NEW_SNI" '
    NR == FNR {
      if (/^  - name: /) {
        dual = ($0 ~ /IPv[46]/)
        delete sni
      }
      if ($1 == "servername:" && $2 == old) sni[index($0, $1)] = FNR
      if (!dual && /^ +reality-opts:$/) change[sni[index($0, $1)]] = 1
      next
    }

    FNR in change {
      sub(/[^ ]+$/, new)
      changed++
    }
    { print }

    END { if (changed != 4) exit 1 }
  ' "$source_file" "$source_file" > "$tmp_file" || error "Mihomo 节点与主 SNI 不一致: $source_file"
}

for target_file in "$MIHOMO_FULL_FILE" "$MIHOMO_NODES_FILE"; do
  update_mihomo_file "$target_file"
done
