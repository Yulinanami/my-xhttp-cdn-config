# ==================================================
# 更新订阅文件并自检
# ==================================================

update_subscriptions() {
  local token_file="/etc/xhttp-cdn/sub_token"
  [[ -f "$token_file" ]] || error "未找到订阅 token，请先运行主脚本"

  local token sub_dir name
  local -a sub_files=(v2rayn-raw.txt v2rayn.txt mihomo-full.yaml mihomo-nodes.yaml)
  token=$(tr -d '\r\n' < "$token_file")
  [[ "$token" =~ ^[a-zA-Z0-9_-]+$ ]] || error "订阅 token 无效"
  sub_dir="/usr/local/nginx/html/sub/${token}"

  stage_files "${sub_files[@]/#/$sub_dir/}"
  cp "$WORK/client-config.txt" "$WORK/v2rayn-raw.txt"
  base64 "$WORK/client-config.txt" | tr -d '\n' > "$WORK/v2rayn.txt"
  cp "$WORK/client-config-mihomo-full.yaml" "$WORK/mihomo-full.yaml"
  cp "$WORK/client-config-mihomo-nodes.yaml" "$WORK/mihomo-nodes.yaml"

  check_subscription() {
    curl -fsS --noproxy '*' --max-time 8 --retry 2 --retry-connrefused \
      --resolve "${SUB_HOST}:443:127.0.0.1" "https://${SUB_HOST}/sub/${token}/$1" |
      cmp -s - "$sub_dir/$1" || error "订阅自检失败: $1"
  }

  apply_config
  for name in "${sub_files[@]}"; do
    check_subscription "$name"
  done
  APPLIED=0
  info "REALITY SNI 已从 $OLD_SNI 改为 $NEW_SNI"
}

update_subscriptions
info "订阅已同步，请在客户端刷新订阅"
