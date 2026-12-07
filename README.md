# Nginx Proxy Manager (Cloudflare DNS 预装版)

基于官方镜像 [`jc21/nginx-proxy-manager`](https://hub.docker.com/r/jc21/nginx-proxy-manager)，**仅额外预装 Certbot Cloudflare DNS 插件**（`certbot-dns-cloudflare` 及其依赖），无需在容器运行时配置代理去 PyPI 下载插件，即可直接通过 Cloudflare DNS Challenge 申请和续期 Let's Encrypt SSL 证书。

## 实现原理

1. **严格对齐上游版本**：构建时直接调用 Nginx Proxy Manager 官方内置脚本 `node /app/scripts/install-certbot-plugins cloudflare`，根据当前版本的 `dns-plugins.json` 与 `CERTBOT_VERSION` 精准安装对应版本的 `certbot-dns-cloudflare` 与 `acme`。
2. **离线可用校验**：
   - 设置 `PIP_DISABLE_PIP_VERSION_CHECK=1`，避免运行期 `pip` 检查自身版本而访问 PyPI 超时。
   - 在镜像构建阶段强制以 `PIP_NO_INDEX=1` 复跑一次安装脚本，并验证 `certbot plugins` 已注册 `dns-cloudflare`，确保容器启动（`setup.js`）及申请证书（`certificate.js`）调用 `installPlugin("cloudflare")` 时完全不依赖 PyPI。
3. **不修改其他任何功能**：保持与官方镜像 100% 兼容，支持 `linux/amd64` 与 `linux/arm64` 双架构。

## 使用方法

### Docker Compose

参考 [`compose.example.yml`](compose.example.yml)：

```yaml
services:
  npm:
    image: ghcr.io/muchstarlight/nginx-proxy-manager-cloudflare:latest
    container_name: nginx-proxy-manager
    restart: unless-stopped
    ports:
      - "80:80"
      - "81:81"
      - "443:443"
    volumes:
      - ./data:/data
      - ./letsencrypt:/etc/letsencrypt
```

启动或更新：

```bash
docker compose pull
docker compose up -d
```

### 镜像标签说明

每次上游发布新版本（例如 `v2.17.1`）后，会自动推送以下标签到 GitHub Container Registry（GHCR）：

- `ghcr.io/muchstarlight/nginx-proxy-manager-cloudflare:latest`
- `ghcr.io/muchstarlight/nginx-proxy-manager-cloudflare:2.17.1`
- `ghcr.io/muchstarlight/nginx-proxy-manager-cloudflare:2.17`
- `ghcr.io/muchstarlight/nginx-proxy-manager-cloudflare:2`

> **提示（GHCR 镜像可见性）**：个人账号首次推送到 GHCR 时，Package 默认可能是 **Private**。
> - 如果希望免登录直接 `docker pull`，可在 GitHub 仓库右侧 **Packages** → 进入镜像页 → **Package settings** → **Change visibility** 改为 **Public**。
> - 如果希望保持私有，请使用具有 `read:packages` 权限的 PAT 执行 `docker login ghcr.io`。

## 自动化更新机制

工作流定义在 [`.github/workflows/sync-and-build.yml`](.github/workflows/sync-and-build.yml)：

- **每日定时检查**：每天北京时间 `10:00`（UTC `02:00`）自动查询上游 `NginxProxyManager/nginx-proxy-manager` 最新稳定版，并检查 Docker Hub 上 `jc21/nginx-proxy-manager:<version>` 的多架构 manifest digest。
- **按需构建推送**：当上游发布新版本或同版本镜像 digest 发生变化时，自动构建 `linux/amd64` + `linux/arm64` 镜像并推送到 GHCR。
- **构建成功后回写仓库**：仅在镜像构建并推送成功后，才自动更新仓库中的 `Dockerfile`（`ARG NPM_VERSION=...`）、`upstream.json` 并推送对应 `v<version>` Git Tag，避免构建失败导致版本号错位。
- **手动触发**：可在 GitHub Actions 页面手动运行 `Sync Upstream NPM & Build GHCR Image`，支持指定 `npm_version` 或勾选 `force_build` 强制重新构建。
