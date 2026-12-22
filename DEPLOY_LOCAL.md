# Clawberry 本地部署说明

## 仓库位置
`/home/deepin/deepseek/workspace/Clawberry`

## 已安装工具链（因系统自带环境不满足要求，使用独立目录）
- **Node.js**: `/home/deepin/.local/nodejs_v24/bin` (v24.22.2)，需加入 PATH
- **Rust 1.92**: `/home/deepin/deepseek/workspace/rust-1.92-install/bin`（通过 USTC 镜像手动下载安装）
- **Cargo 镜像**: 项目内 `.cargo/config.toml` 使用 USTC crates.io 镜像
- **npm 缓存**: 项目内 `.npm-cache`（系统默认缓存目录只读）

## 构建产物
- 前端: `app/dist/`（生产构建，`npm --prefix app run build`）
- 后端: `target/release/tinyclaw`（`cargo build --locked --release`）

## 运行中的服务

### 1. 完整应用（Rust Gateway + 前端）
- **地址**: http://127.0.0.1:8080/
- **模式**: `--local-ui`（loopback-only，无需 token）
- **配置**: `.runtime/config.toml`
- **启动命令**:
  ```bash
  cd /home/deepin/deepseek/workspace/Clawberry
  nohup setsid ./target/release/tinyclaw \
    --config-dir ./.runtime gateway \
    --host 127.0.0.1 --port 8080 --local-ui \
    > gateway.log 2>&1 < /dev/null &
  ```
- **健康检查**: `curl http://127.0.0.1:8080/health`

### 2. 样例 UI（Vite 开发服务器，无需 API key）
- **地址**: http://127.0.0.1:5174/?mode=sample
- **启动**: `./start-clawberry.sh`
- 注：5173 端口被系统其他服务占用，故使用 5174

## 启用真实 AI 对话
1. 复制 `.env.example` 为 `.env.local`
2. 填入 `ANTHROPIC_API_KEY`
3. 重启 gateway（读取 `.env.local` 需通过 `scripts/dev-local.py --local` 启动）

## 停止服务
```bash
kill $(pgrep -f 'tinyclaw.*gateway')       # Gateway
kill $(pgrep -f 'vite.*5174')              # 样例 UI
```

---

## 更新：LAN 绑定 + OpenRouter 实测（2026-12-21）

### 当前配置 `.runtime/config.toml`
- `default_provider = "openrouter"`，`default_model = "openrouter/free"`
- API key 写入 `api_key`（文件权限 600）；OpenRouter key 有效（$100 额度，免费层 50 次/天，有效期至 2027-04-25）
- `[gateway] allow_public_bind = true`，`local_ui = false`

### 运行中的 Gateway（LAN 模式）
- 绑定 `172.16.130.54:8080`（本机 LAN IP，hostname -I 第一个）
- 启动命令：
  ```bash
  cd /home/deepin/deepseek/workspace/Clawberry
  nohup setsid ./target/release/tinyclaw --config-dir ./.runtime gateway \
    --host 172.16.130.54 --port 8080 > gateway.log 2>&1 < /dev/null &
  ```
- **注意**：LAN 绑定必须用配对模式（不能用 `--local-ui`，它在源码里强制要求 loopback）
- 配对码在 gateway.log 里，每次重启变化；用 `POST /pair` + `X-Pairing-Code` 换取 token，再用 `Authorization: Bearer <token>` 调用 `/webhook`

### 验证结果
- `curl http://172.16.130.54:8080/health` → status ok
- CLI 对话：`tinyclaw --config-dir ./.runtime chat janet -m "..."` → OpenRouter 返回正常中文回复
- 端到端：配对后 POST `/webhook` `{"message":"请只回复: gateway-ok"}` → `{"model":"openrouter/free","response":"gateway-ok"}`

### 踩坑
- `anthropic/claude-sonnet-4-20250514` 不是 OpenRouter 有效模型 ID
- `anthropic/claude-sonnet-5.5` 在本机区域被 403 拒绝（"not available in your region"）
- 最终用 `openrouter/free`（自动路由免费模型）成功

### 安全提醒
- API key 已存于 `.runtime/config.toml`（600 权限，gitignore），不要提交或外传
- LAN 绑定意味着同网段可访问，配对码是一次性的，请勿泄露 gateway.log

---

## 更新：5174 样例 UI 与手机端适配说明（2026-12-21）

### 5174 样例 UI 是什么
- 是 Clawberry 的**样例工作区预览**（虚构 sample data，无需 API key）
- 与 8080 真实应用**共用同一套 React 组件**，内容几乎一样，只是数据来源不同：
  - 5174：虚构演示数据（Janet/Harley 双 agent、Focus Threads、Tasks、Approvals、Files、Activity、示例对话、设置面板）
  - 8080：真实 gateway API 数据
- 入口：`http://172.16.130.54:5174/?mode=sample`（实际走 prototype/main.tsx，页面标识 "preview"）

### 5174 打不开的原因与修复
- 原因：Vite dev server 默认只绑定 `127.0.0.1`，从 LAN IP 或其他设备访问失败
- 修复：已重启为绑定 `0.0.0.0`
  ```bash
  export PATH=/home/deepin/.local/nodejs_v24/bin:$PATH
  cd /home/deepin/deepseek/workspace/Clawberry
  nohup setsid npm --prefix app run dev -- --host 0.0.0.0 --port 5174 --strictPort \
    > app-dev-lan.log 2>&1 < /dev/null &
  ```
- 现 LAN 与 loopback 访问均 HTTP 200；绑定 0.0.0.0 意味着同网段可访问

### 手机端适配对比（Playwright 视口 390×844 实测）
| 项目 | 5174 样例 UI | 8080 真实应用 |
|---|---|---|
| 根 class | `prototype` | `prototype connected-workspace` |
| sidebar | 隐藏（display:none，改用移动导航） | 显示（display:flex） |
| 横向溢出 | 无（bodyScrollWidth=390） | 无（bodyScrollWidth=390） |

- 5174 在手机上适配更彻底（隐藏侧边栏、移动导航）；8080 真实应用侧边栏仍显示，但同样无横向溢出
- 差异疑与 `connected-workspace` 类有关
- **决定：暂不改动手机适配**。如需优化，正规做法是改源码重新构建（直接改 app/dist 会被下次 `npm run build` 覆盖）

### 资源占用快照（2026-12-21 测量，进程重启后会变）
| 进程 | PID | RSS | 说明 |
|---|---|---|---|
| tinyclaw gateway | 9909 | ~21 MB | Rust release，极轻量 |
| Vite dev server | 65 | ~147 MB | Node.js，内存大头 |
| npm run dev（父） | 51 | ~79 MB | |
| sh（中转） | 64 | ~0.5 MB | |

- 合计约 247 MB，占系统 15.5 GB 内存约 1.6%
- 两套前端冗余：5174 的 Vite（样例 UI）+ 8080 gateway 直接 serve app/dist（不额外占内存）
- 若日后不需要样例 UI，可停掉 5174 省约 147 MB

### 语言
- Web UI 无 i18n，全硬编码英文；用户确认用浏览器自动翻译即可，不做汉化

---

## 更新：中文界面 + 手机端卡片遮挡修复（2026-12-22）

### 源码改动（已重新构建 app/dist）
- 新增 `app/src/prototype/i18n-zh.ts`：集中式中文映射（`zh()` 精确匹配 + `zhTpl()` 占位符模板），专名（Janet/Harley/Clawberry/Claude）保留原文
- 修改 `connected.tsx`（侧栏/顶栏/底栏/卡片/连接页）、`settings.tsx`、`live-settings.tsx`、`live-chat.tsx`：UI 显示文本走 `zh()`/`zhTpl()`，状态值（如 view="Chat"）不变
- 已验证：侧栏 9/9 中文（智能体/对话/专注话题/任务/文件/日历/动态/审批/记忆），设置面板全中文（通用/外观/浅色/深色/模型档位/管理模型/保存设置等），专名全部保留

### 手机端卡片遮挡修复
- 问题：8080 真实应用在 <1150px 时 `.live-insights-panel`（"AT A GLANCE" 概览卡）以 `position:static` 插入内容流，高约 340px，挤压/遮挡聊天输入框
- 修复：`prototype.css` 在 `@media (max-width: 1149px)` 中对该面板加 `display:none !important`（桌面端 ≥1150px 仍作独立第三列显示）
- 已验证：手机视口 390×844 下卡片 display=none，输入框 bottom=807（视口 844）可见；桌面 1440×900 下卡片 display=block

### 构建与部署
- `npm --prefix app run build` 成功（tsc + vite），dist 由 gateway 直接 serve，无需重启 gateway
- 重新配对生成 token 后验证全套 UI 正常（token 只存内存，刷新需重新输入）

### 常驻服务
- 用户决定：暂不做 systemd 常驻服务，最后由用户手动添加。相关文件已备好但未启用：
  - `/home/deepin/deepseek/workspace/.systemd-user/units/clawberry-gateway.service`（unit 模板）
  - `/home/deepin/deepseek/workspace/.systemd-user/clawberry-run.sh`（可执行启动脚本）
- 注：本机 `/home` 只读（仅 workspace 可写），`~/.config/systemd/user` 无法写入；`systemctl --user` 客户端连不上 bus，但 gdbus 可直接调 systemd1 Manager 的 `StartTransientUnit`（已验证可启动 transient unit）
