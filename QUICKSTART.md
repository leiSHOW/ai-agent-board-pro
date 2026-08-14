# AI Agent Board 快速上手

本文档基于本机实际部署环境（WSL2 Ubuntu）编写，用于快速上手 AI Agent Board。

## 1. 这是什么

一个可拖拽的 Kanban 看板，把编码任务派给 AI 编程 Agent（GitHub Copilot、Claude Code、OpenAI Codex、OpenCode、OpenClaw 等）执行。任务进入 "In Progress" 后，Agent 会规划、执行并实时回传进度（终端风格的事件流），完成后可在本地合并分支或创建 GitHub PR。

## 2. 访问地址

| 服务 | 地址 |
|---|---|
| Web 界面（Windows 浏览器） | <http://localhost:28081> |
| API 服务 | <http://localhost:28080> |
| 健康检查 | <http://localhost:28080/api/health> |

原项目默认端口 8080/8081 在本机已被占用，已改为 28080（服务端）/ 28081（客户端）。

## 3. 服务管理（systemd 用户服务）

服务由 systemd 用户服务 `agentboard` 托管，WSL 重启后会自动拉起。

```bash
systemctl --user status agentboard          # 查看状态
systemctl --user restart agentboard         # 重启
systemctl --user stop agentboard            # 停止
journalctl --user -u agentboard -f          # 实时日志
tail -f ~/AIAgentBoard/ai-agent-board/.run/dev.log   # 应用日志文件
```

快捷脚本（在仓库根目录）：

```bash
./start-agentboard.sh start                 # 重启并验证（WSL 内 + Windows 侧）
./start-agentboard.sh status                # 状态
./start-agentboard.sh logs                  # 最近日志
./start-agentboard.sh stop                  # 停止
```

### Windows 无法访问时（localhost 转发失效）

WSL2 的 localhost 转发在睡眠唤醒或 VPN 干扰后可能失效：

```bash
# 方案 1：重启 WSL（服务会自动拉起）
wsl --shutdown
# 重新打开 WSL 终端即可

# 方案 2：切换为 WSL IP 直连（不依赖 localhost 转发）
./start-agentboard.sh host-expose           # 脚本会输出 http://<WSL-IP>:28081
./start-agentboard.sh host-localhost        # 切回 localhost 模式
```

注意：本机 Windows 装有代理客户端（127.0.0.1:7897），若浏览器打不开 localhost 页面，请关闭该代理或将 localhost 加入绕过列表。

## 4. 基本使用流程

1. **创建任务**：点击界面上的 "New Task"（或按 `N`），填写标题、描述、优先级
2. **拖入 In Progress**：把卡片拖到 "In Progress" 列，Agent 配置面板自动打开
3. **配置运行**：设置仓库路径、分支名、Agent 类型、是否使用 git worktree（隔离工作区）
4. **点击 Start Agent**：Agent 开始工作，命令、输出、文件改动实时流式显示
5. **审核结果**：查看执行命令、修改的文件、输出产物
6. **合并或提 PR**：本地合并分支到 main，或仓库有 GitHub remote 时创建 PR（worktree 会自动清理）

其他操作：

- **任务组（Task Groups）**：按 `G` 或点击 "New Group"，一次创建 2-20 个关联任务，用并行度滑块控制同时运行的 Agent 数量
- **快捷键**：`N` 新建任务，`G` 新建任务组，`Esc` 关闭面板
- **搜索/过滤**：按 Agent 类型、状态、优先级过滤排序
- **归档**：完成任务可归档，不占用看板视野
- **主题切换**：支持深色/浅色模式

## 5. 本机可用的 Agent

服务启动时自动检测已安装的 Agent CLI：

| Agent | 状态 | 说明 |
|---|---|---|
| GitHub Copilot | 可用 | CLI 已安装认证 |
| OpenCode | 可用 | 已安装认证 |
| OpenClaw | 可用 | 已安装，ACP 桥接已初始化 |
| Claude Code | 不可用 | 安装在 Windows 侧（/mnt/e/nodejs/node_global），Linux 服务进程找不到 |
| OpenAI Codex | 不可用 | 同上，Windows 侧安装 |
| Hermes Agent | 不可用 | 未安装 |

> 如果某个已安装的 CLI 显示 "not found in PATH"：该 CLI 必须位于 systemd 服务进程的 PATH 中（当前含 `/home/lydl/.npm-global/bin`、`/home/lydl/.local/bin`、`/home/lydl/.kimi-code/bin`）。安装到其他位置时，把目录追加到 `~/.config/systemd/user/agentboard.service` 的 `Environment=PATH=` 并重启服务，或重启后刷新页面。
> 替代方案：在 `packages/server/.env` 中为指定 Agent 设置绝对路径，如 `OPENCLAW_COMMAND=/home/lydl/.npm-global/bin/openclaw`。

## 6. 常用环境变量

配置文件位于：
- `packages/server/.env` — 服务端（端口、CORS、Host 白名单等）
- `packages/client/.env` — 客户端（Vite 端口、API 代理目标等）

| 变量 | 本机当前值 | 说明 |
|---|---|---|
| `PORT` | 28080 | API 服务端口 |
| `HOST` | 127.0.0.1 | 绑定地址，保持回环 |
| `ALLOWED_ORIGINS` | 含 `http://localhost:28081` | CORS 白名单，改客户端端口必须同步 |
| `ALLOWED_HOSTS` | localhost,127.0.0.1 | WebSocket 升级的 Host 白名单 |
| `API_URL` | `http://localhost:28080` | Vite 代理目标 |
| `VITE_PORT` | 28081 | Vite 端口（已改源码支持该变量） |
| `API_KEY` / `VITE_API_KEY` | 未设置 | 设置后启用 Bearer 认证（生产建议设置） |
| `DATABASE_URL` | 未设置 | 不设置用 SQLite（零配置）；设置则用 PostgreSQL |
| `AGENT_TIMEOUT_MS` | 默认 3600000 | 单任务最大执行时长（60 分钟），任务可覆盖 1-240 分钟 |
| `ALLOWED_REPO_ROOTS` | 默认 $HOME 等 | Agent 可访问的仓库根目录白名单 |

## 7. 数据与目录

- **数据库**：默认 SQLite，位于 `packages/server/data/agentboard.db`（零配置）
- **项目仓库克隆目录**：默认 `~/agentboard/projects`（Agent Board 配置 `config.json` 的 cloneRoot，可在界面修改）
- **服务日志**：`ai-agent-board/.run/dev.log`

## 8. 开发与测试

```bash
cd ~/AIAgentBoard/ai-agent-board
npm run dev:server      # 只跑 API（注意 systemd 服务需先停止，否则端口冲突）
npm run dev:client      # 只跑 Vite
npm run gate:required   # 提交前门禁：客户端构建 + 服务端构建 + E2E 测试
```

## 9. 常见问题

| 现象 | 处理 |
|---|---|
| 浏览器打不开 localhost:28081 | 检查服务 `systemctl --user status agentboard`；检查 Windows 代理是否拦截 localhost |
| Agent 显示 "CLI not found in PATH" | 见第 5 节：CLI 不在服务进程 PATH 中 |
| 睡眠唤醒后 Windows 无法访问 | localhost 转发失效，见第 3 节方案 1/2 |
| 8080/8081 端口冲突提示 | 本机 Docker 已占用这两个端口，本项目已改用 28080/28081 |
| 任务执行超时 | 默认 60 分钟，可在任务配置中设置 1-240 分钟的时间限制 |
| 需要 API 认证 | 在两个 .env 中同时设置 `API_KEY` 和 `VITE_API_KEY` 并重启服务 |
