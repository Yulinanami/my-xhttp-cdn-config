# ==================================================
# 追加客户端节点
# ==================================================

NODE_V4_UP_NAME="上行 xhttp+Reality IPv4 | 下行 xhttp+Reality IPv6"
NODE_V6_UP_NAME="上行 xhttp+Reality IPv6 | 下行 xhttp+Reality IPv4"
NODE_V4_UP_TAG="%E4%B8%8A%E8%A1%8C%20xhttp%2BReality%20IPv4%20%7C%20%E4%B8%8B%E8%A1%8C%20xhttp%2BReality%20IPv6"
NODE_V6_UP_TAG="%E4%B8%8A%E8%A1%8C%20xhttp%2BReality%20IPv6%20%7C%20%E4%B8%8B%E8%A1%8C%20xhttp%2BReality%20IPv4"

if [[ -n "$BASE_EXTRA_ENC" ]]; then
  BASE_EXTRA_JSON=$(urldecode "$BASE_EXTRA_ENC")
fi

build_reality_download_extra() {
  local download_ip="$1"
  local download_domain="$2"
  local download_json

  download_json="\"downloadSettings\":{\"address\":\"$(json_escape "$download_ip")\",\"port\":443,\"network\":\"xhttp\",\"security\":\"reality\",\"realitySettings\":{\"show\":false,\"serverName\":\"$(json_escape "$download_domain")\",\"fingerprint\":\"chrome\",\"shortId\":\"$(json_escape "$SHORT_ID")\",\"publicKey\":\"$(json_escape "$PUBLIC_KEY")\"},\"xhttpSettings\":{\"host\":\"\",\"path\":\"$(json_escape "$XHTTP_PATH")\",\"mode\":\"auto\"${BASE_EXTRA_JSON:+,\"extra\":${BASE_EXTRA_JSON}}}}"

  if [[ -n "$BASE_EXTRA_JSON" ]]; then
    rawurlencode "${BASE_EXTRA_JSON%\}},${download_json}}"
  else
    rawurlencode "{${download_json}}"
  fi
}

sed -i "/#${NODE_V4_UP_TAG}\$/d" "$V2RAYN_FILE"
sed -i "/#${NODE_V6_UP_TAG}\$/d" "$V2RAYN_FILE"
printf '%s\n%s\n' \
  "vless://${UUID2}@$(format_uri_host "$IPV4_ADDRESS"):443?encryption=${VLESSENC_ENCRYPTION}&security=reality&sni=${REALITY_DOMAIN_V4}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID}&type=xhttp&path=${XHTTP_PATH}&mode=auto&extra=$(build_reality_download_extra "$IPV6_ADDRESS" "$REALITY_DOMAIN_V6")#${NODE_V4_UP_TAG}" \
  "vless://${UUID2}@$(format_uri_host "$IPV6_ADDRESS"):443?encryption=${VLESSENC_ENCRYPTION}&security=reality&sni=${REALITY_DOMAIN_V6}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID}&type=xhttp&path=${XHTTP_PATH}&mode=auto&extra=$(build_reality_download_extra "$IPV4_ADDRESS" "$REALITY_DOMAIN_V4")#${NODE_V6_UP_TAG}" >> "$V2RAYN_FILE"
chown "$(stat -c '%u:%g' "$USER_HOME")" "$V2RAYN_FILE"

build_download_settings_block() {
  local download_ip="$1"
  local download_domain="$2"
  local source_file="$3"

  cat <<EOF
      download-settings:
        path: ${XHTTP_PATH}
        server: ${download_ip}
        port: 443
        tls: true
        alpn:
          - h2
        servername: ${download_domain}
        client-fingerprint: chrome
EOF

  awk '
    /^  - name: xhttp\+Reality 上下行不分离/ { in_node=1; next }
    in_node && (/^  - name: / || /^proxy-groups:/) { exit }
    in_node && /^      x-padding-/ { sub(/^      /, "        "); print }
  ' "$source_file"

  cat <<EOF
        reality-opts:
          public-key: ${PUBLIC_KEY}
          short-id: ${SHORT_ID}
          support-x25519mlkem768: true
        reuse-settings:
          max-concurrency: "16-32"
          c-max-reuse-times: "0"
          h-max-reusable-secs: "1800-3000"
EOF

  awk '
    /^  - name: xhttp\+Reality 上下行不分离/ { in_node=1; next }
    in_node && (/^  - name: / || /^proxy-groups:/) { exit }
    in_node && /h-keep-alive-period:/ {
      print "          h-keep-alive-period: 0"
      exit
    }
  ' "$source_file"
}

build_mihomo_node_block() {
  local node_name="$1"
  local upload_ip="$2"
  local download_ip="$3"
  local upload_domain="$4"
  local download_domain="$5"
  local source_file="$6"

  awk -v node_name="$node_name" -v upload_ip="$upload_ip" -v upload_domain="$upload_domain" '
    /^  - name: xhttp\+Reality 上下行不分离/ {
      in_node=1
      print "  - name: " node_name
      next
    }
    in_node && (/^  - name: / || /^proxy-groups:/) { exit }
    !in_node { next }
    /^    server:/ { print "    server: " upload_ip; next }
    /^    servername:/ { print "    servername: " upload_domain; next }
    { print }
  ' "$source_file"

  build_download_settings_block "$download_ip" "$download_domain" "$source_file"
}

update_mihomo_file() {
  local source_file="$1"
  local node_file tmp_file

  grep -q '^  - name: xhttp+Reality 上下行不分离' "$source_file" ||
    error "未找到 Mihomo 的 xhttp+Reality 上下行不分离节点: $source_file"

  node_file=$(mktemp)
  tmp_file=$(mktemp)
  {
    build_mihomo_node_block "$NODE_V4_UP_NAME" "$IPV4_ADDRESS" "$IPV6_ADDRESS" "$REALITY_DOMAIN_V4" "$REALITY_DOMAIN_V6" "$source_file"
    echo ""
    build_mihomo_node_block "$NODE_V6_UP_NAME" "$IPV6_ADDRESS" "$IPV4_ADDRESS" "$REALITY_DOMAIN_V6" "$REALITY_DOMAIN_V4" "$source_file"
  } > "$node_file"

  awk -v v4_name="$NODE_V4_UP_NAME" -v v6_name="$NODE_V6_UP_NAME" -v node_file="$node_file" '
    skip && !(/^  - name: / || /^proxy-groups:/) { next }
    skip { skip=0 }

    $0 == "  - name: " v4_name || $0 == "  - name: " v6_name {
      skip=1
      next
    }

    /^proxy-groups:/ {
      while ((getline line < node_file) > 0) print line
      print ""
      inserted=1
      print
      next
    }

    { print }

    END {
      if (!inserted) {
        print ""
        while ((getline line < node_file) > 0) print line
      }
    }
  ' "$source_file" > "$tmp_file"

  cat "$tmp_file" > "$source_file"
  rm -f "$node_file" "$tmp_file"
}

for target_file in "$MIHOMO_FULL_FILE" "$MIHOMO_NODES_FILE"; do
  update_mihomo_file "$target_file"
done
chown "$(stat -c '%u:%g' "$USER_HOME")" "$MIHOMO_FULL_FILE" "$MIHOMO_NODES_FILE"
