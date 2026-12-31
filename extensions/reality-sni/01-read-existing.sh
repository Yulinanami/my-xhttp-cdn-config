# ==================================================
# 读取已有节点参数
# ==================================================

echo -e "\n${CYAN}[+] 修改 REALITY SNI${NC}\n"
echo -e "${YELLOW}[+] 前置条件${NC}"
echo "  1. 已经成功运行主脚本"
echo "  2. 保留主脚本生成的客户端配置与订阅文件"
echo ""

find_client_files
info "读取已有客户端配置: $USER_HOME"

REALITY_LINE=$(grep -F '#reality%2Bvision' "$V2RAYN_FILE" | head -n1 | tr -d '\r' || true)
[[ -n "$REALITY_LINE" ]] || error "未找到 reality+vision 节点，无法自动读取参数"

OLD_SNI=$(get_query_param "$REALITY_LINE" "sni" || true)
valid_domain "$OLD_SNI" || error "无法读取 Vision 节点的 SNI"

# 订阅站点使用 Nginx 的原域名，与 REALITY 握手 SNI 独立。
SUB_HOST=$(awk '
  $1 == "server_name" { host = $2; sub(/;$/, "", host) }
  $1 == "location" && $3 == "/sub/" { print host; exit }
' /etc/nginx/nginx.conf)
valid_domain "$SUB_HOST" || error "未找到 Nginx 订阅域名"

# 来源 https://bulianglin.com/archives/nicename.html
DOMAINS=(
  amd.com aws.com c.6sc.co j.6sc.co
  b.6sc.co intel.com r.bing.com th.bing.com
  www.amd.com www.aws.com www.xbox.com www.sony.com
  rum.hlx.page www.bing.com www.wowt.com www.intel.com
  www.tesla.com www.xilinx.com www.oracle.com c.marsflag.com
  www.nvidia.com snap.licdn.com aws.amazon.com drivers.amd.com
  cdn.bizibly.com s.go-mpulse.net tags.tiqcdn.com cdn.bizible.com
  cdn.userway.org download.amd.com d1.awsstatic.com s0.awsstatic.com
  mscom.demdex.net a0.awsstatic.com apps.mzstatic.com sisu.xboxlive.com
  s.mp.marsflag.com images.nvidia.com vs.aws.amazon.com c.s-microsoft.com
  beacon.gtv-pub.com ts4.tc.mm.bing.net ts3.tc.mm.bing.net d2c.aws.amazon.com
  ts1.tc.mm.bing.net ce.mf.marsflag.com d0.m.awsstatic.com t0.m.awsstatic.com
  ts2.tc.mm.bing.net tag.demandbase.com assets-www.xbox.com logx.optimizely.com
  azure.microsoft.com aadcdn.msftauth.net d.oracleinfinity.io assets.adobedtm.com
  lpcdn.lpsnmedia.net res-1.cdn.office.net is1-ssl.mzstatic.com electronics.sony.com
  acctcdn.msftauth.net cdnssl.clicktale.net catalog.gamepass.com consent.trustarc.com
  gsp-ssl.ls.apple.com munchkin.marketo.net s.company-target.com cdn77.api.userway.org
  cua-chat-ui.tesla.com assets-xbxweb.xbox.com ds-aksb-a.akamaihd.net static.cloud.coveo.com
  api.company-target.com devblogs.microsoft.com s7mbrstream.scene7.com fpinit.itunes.apple.com
  digitalassets.tesla.com d.impactradius-event.com downloadmirror.intel.com iosapps.itunes.apple.com
  se-edge.itunes.apple.com publisher.liveperson.net tag-logger.demandbase.com services.digitaleast.mobi
  configuration.ls.apple.com gray-wowt-prod.gtv-cdn.com visualstudio.microsoft.com prod.log.shortbread.aws.dev
  amp-api-edge.apps.apple.com store-images.s-microsoft.com cdn-dynmedia-1.microsoft.com github.gallerycdn.vsassets.io
  prod.pa.cdn.uis.awsstatic.com a.b.cdn.console.awsstatic.com d3agakyjgjv5i8.cloudfront.net vscjava.gallerycdn.vsassets.io
  location-services-prd.tesla.com ms-vscode.gallerycdn.vsassets.io ms-python.gallerycdn.vsassets.io gray-config-prod.api.arc-cdn.net
  i7158c100-ds-aksb-a.akamaihd.net downloaddispatch.itunes.apple.com res.public.onecdn.static.microsoft gray.video-player.arcpublishing.com
  gray-config-prod.api.cdn.arcpublishing.com img-prod-cms-rt-microsoft-com.akamaized.net prod.us-east-1.ui.gcr-chat.marketing.aws.dev
)

choose_tested_sni() {
  local domain start choice i cmd
  local -a batch

  for cmd in shuf timeout openssl; do
    command -v "$cmd" >/dev/null 2>&1 || error "测速需要 $cmd"
  done

  while true; do
    info "VPS → 候选域名 TLS 握手耗时（含 DNS、TCP，超时 1 秒）"
    mapfile -t batch < <(printf '%s\n' "${DOMAINS[@]}" | shuf -n 10)
    [[ ${#batch[@]} -eq 10 ]] || error "随机抽取失败，请检查 shuf"

    for i in "${!batch[@]}"; do
      domain=${batch[i]}
      printf '%2d. %-44s ' "$((i + 1))" "$domain"
      start=$(now_ms)
      if timeout 1 openssl s_client -connect "$domain:443" -servername "$domain" </dev/null >/dev/null 2>&1; then
        echo "$(($(now_ms) - start)) ms"
      else
        echo "超时或握手失败"
      fi
    done

    printf '11. 换一批\n 0. 返回\n\n'
    while true; do
      read -rp "请选择: " choice
      case "$choice" in
        0) return ;;
        11) break ;;
        [1-9]|10) NEW_SNI=${batch[choice - 1]}; return ;;
      esac
    done
  done
}

info "当前 REALITY SNI: $OLD_SNI"
NEW_SNI=""
while [[ -z "$NEW_SNI" ]]; do
  echo ""
  echo "1. 手动输入 SNI"
  echo "2. 随机抽取 10 个域名测速"
  echo "0. 退出"
  echo ""
  read -rp "请选择: " REPLY
  case "$REPLY" in
    1) read -rp "请输入新 SNI（仅域名）: " NEW_SNI ;;
    2) choose_tested_sni ;;
    0) exit 0 ;;
    *) continue ;;
  esac

  if [[ -n "$NEW_SNI" ]] && ! valid_domain "$NEW_SNI"; then
    warn "域名格式无效"
    NEW_SNI=""
  fi
done

NEW_SNI=${NEW_SNI,,}
if [[ "$NEW_SNI" == "$OLD_SNI" ]]; then
  info "SNI 未改变"
  exit 0
fi
