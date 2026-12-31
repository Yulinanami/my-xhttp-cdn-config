# XHTTP + CDN 上下行分离配置指南

> **推荐文章1**：XHTTP 原理、上下行分离、抗审查：https://habr.com/en/articles/990208/
> 
> **推荐文章2**：DNS 泄露：https://github.com/meooxx/blog/issues/31
>
> **注意**：V2rayN v7.19.5+ 的 TUN 模式可能不稳定导致XHTTP节点无法使用，需要打开旧版 TUN 保护。
> PR：https://github.com/2dust/v2rayN/pull/9005

这个仓库记录 443 端口上用 Xray-core 搭 XHTTP + CDN 的步骤，包括环境准备、服务端配置和客户端模板。
支持小火箭、Xray 和 Mihomo，支持 IPv4 和 IPv6。

## 模式

可以搭建这 5 种模式：

1. Reality Vision 直连
2. XHTTP + Reality 上下行不分离
3. 上行 XHTTP + TLS + CDN，下行 XHTTP + Reality
4. XHTTP + TLS + H2
5. 上行 XHTTP + Reality，下行 XHTTP + TLS + CDN

## 安全性

- VLESS Encryption：防止 CDN 中间人看到未加密的 http 流量（如果有的话）
- 只有过 CDN 的 XHTTP 入站开 vlessenc，Vision 直连不用
- 回落可以反向代理网站，也可以用上传的 `index.html` 静态页面
- `xpadding`：绕过 CDN 潜在的检测
- `ECH`：加密 TLS 握手里的 SNI

## 流程图（去程 + 回程）

[流程图.md](./docs/5.流程图.md)

## 手动部署（以Ubuntu24.04为例）

按以下顺序进行操作部署：

1. [环境配置.md](./docs/1.环境配置.md)：Cloudflare、Xray、证书、Nginx。
2. [文件配置.md](./docs/2.文件配置.md)：Nginx 和 Xray 配置。
3. [xpadding配置.md](./docs/3.xpadding配置.md)：给 Xray / v2rayN / Mihomo 加 xpadding。
4. [ECH配置.md](./docs/4.ECH配置.md)：给 CDN-TLS 节点加 ECH。
5. [拓展-上下行不同CDN.md](./docs/6.拓展-上下行不同CDN.md)：上行 CDN-A / 下行 CDN-B。
6. [拓展-上下行IPv4IPv6.md](./docs/7.拓展-上下行IPv4IPv6.md)：上行 IPv4 / 下行 IPv6。
7. [拓展-XHTTP-H3.md](./docs/8.拓展-XHTTP-H3.md)：XHTTP H3、H2/H3 上下行分离。
8. [拓展-Hysteria2.md](./docs/9.拓展-Hysteria2.md)：Hysteria2。
9. [卸载.md](./docs/卸载.md)：卸 Xray、Nginx、ACME、Hysteria2。
10. [客户端模板.txt](./客户端模板.txt)：复制到 V2rayN，替换 `YOUR_*`。
11. [客户端模板-mihomo.yaml](./客户端模板-mihomo.yaml)：替换 `YOUR_*` 后导入 Mihomo。

---

## 脚本部署

> **提示**：脚本可以重复运行生成新的部署配置。
> 运行脚本前先在 Cloudflare 完成这些：
>
> 1. Reality 域名 DNS → 仅 DNS（灰色云朵）
> 2. CDN 域名 DNS → 代理开启（橙色云朵）
> 3. SSL/TLS 加密 → 完全（严格）
> 4. 网络 → gRPC → 已开启
> 5. 缓存规则（建议） → XHTTP 路径绕过缓存，步骤见 [环境配置.md](./docs/1.环境配置.md)。

虽然脚本会生成默认 `index.html`，但是最好换成更丰富完整的页面。
将 `dist` 文件夹上传到 `/var/www/`，每个入口域名使用独立的 `/var/www/dist/<域名>/index.html`；可用 [SingleFile](https://chromewebstore.google.com/detail/singlefile/mpiodijhokgodhhofbcjdecpffjipkle?hl=zh-CN&utm_source=ext_sidebar) 抓取网页。

根据不同类型的 Linux 发行版来选择部署指令：

1. [systemd 发行版（Debian / Ubuntu 等大部分发行版）](./docs/脚本部署-systemd.md)
2. [Alpine Linux](./docs/脚本部署-Alpine.md)

因为 XHTTP-H2 和 XHTTP-H3 的客户端配置 SNI 填的是过 CDN 的域名，所以可以选择填写不同的客户端的 IP 地址 / server 配置 ，让它们走直连还是过 CDN：
1. 过CDN：填写 CDN 域名或者 CDN 的 IP 地址。
2. 直连：填写服务器的 IP 地址。

当然，对于 XHTTP 上行和下行配置里的 IP 地址和 server 配置，你同样也可以使用上面的方式来选择上下行是否走直连和过 CDN。 

---

### 输出文件

脚本会生成：

- `~/client-config.txt`：V2RayN / Shadowrocket 节点
- `~/client-config-mihomo-full.yaml`：Mihomo 完整分流配置
- `~/client-config-mihomo-nodes.yaml`：Mihomo 纯节点配置（如果你有自己的分流配置，可以使用这个）
- `~/subscription-links.txt`：订阅链接汇总
- `~/subscription-*.png`：订阅二维码

---

## 个人开发与发布

改完模块或模板后，在仓库根目录执行这些命令生成新的安装脚本：

```bash
bash .github/scripts/build-install.sh
bash .github/scripts/build-dual-cdn.sh
bash .github/scripts/build-dual-ip.sh
bash .github/scripts/build-quic.sh
bash .github/scripts/build-hysteria2.sh
bash .github/scripts/build-reality-sni.sh
```

这会在 `dist/` 目录生成：

- `install.sh`
- `install-xpadding.sh`
- `add-dual-cdn.sh`
- `add-dual-ip.sh`
- `add-quic.sh`
- `add-hysteria2.sh`
- `change-reality-sni.sh`

---

## 参考资料

见 [参考资料](./docs/参考资料.md)。
