#!/usr/bin/env bash
set -u

REPO="/home/lydl/AIAgentBoard/ai-agent-board"
SERVER_ENV="$REPO/packages/server/.env"
CLIENT_ENV="$REPO/packages/client/.env"
SERVER_PORT=28080
CLIENT_PORT=28081
LOG="$REPO/.run/dev.log"

wsl_ip() {
  ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i=1;i<=NF;i++) if ($i=="src") {print $(i+1); exit}}'
}

wait_health() {
  for i in $(seq 1 60); do
    if curl -s -m 2 "http://127.0.0.1:$SERVER_PORT/api/health" >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  return 1
}

write_localhost_env() {
  cat > "$SERVER_ENV" <<EOF
PORT=$SERVER_PORT

HOST=127.0.0.1

ALLOWED_ORIGINS=http://localhost:$CLIENT_PORT,http://localhost:4175,http://localhost:4176

ALLOWED_HOSTS=localhost,127.0.0.1
EOF
  cat > "$CLIENT_ENV" <<EOF
HOST=127.0.0.1
VITE_ALLOWED_HOSTS=localhost,127.0.0.1
API_URL=http://localhost:$SERVER_PORT
VITE_PORT=$CLIENT_PORT
EOF
}

write_exposed_env() {
  local ip
  ip="$(wsl_ip)"
  [ -n "$ip" ] || { echo "无法获取 WSL IP"; exit 1; }
  cat > "$SERVER_ENV" <<EOF
PORT=$SERVER_PORT

HOST=0.0.0.0

ALLOWED_ORIGINS=http://localhost:$CLIENT_PORT,http://$ip:$CLIENT_PORT,http://localhost:4175,http://localhost:4176

ALLOWED_HOSTS=localhost,127.0.0.1,$ip
EOF
  cat > "$CLIENT_ENV" <<EOF
HOST=0.0.0.0
VITE_ALLOWED_HOSTS=localhost,127.0.0.1,$ip
API_URL=http://localhost:$SERVER_PORT
VITE_PORT=$CLIENT_PORT
EOF
  echo "$ip" > "$REPO/.run/exposed-ip"
}

start() {
  systemctl --user enable agentboard >/dev/null 2>&1
  systemctl --user restart agentboard
  if wait_health; then
    echo "WSL 内验证: $(curl -s http://127.0.0.1:$SERVER_PORT/api/health)"
  else
    echo "服务未就绪，最近日志："
    tail -20 "$LOG"
    exit 1
  fi
}

check_windows() {
  local url="$1"
  local code
  code=$(powershell.exe -NoProfile -Command "curl.exe --noproxy '*' -s -m 8 -o NUL -w '%{http_code}' '$url'" 2>/dev/null | tr -d '\r' | tail -1)
  echo "${code:-不可达}"
}

case "${1:-start}" in
  start)
    start
    echo "Windows 侧: 页面 http://localhost:$CLIENT_PORT -> $(check_windows "http://localhost:$CLIENT_PORT")"
    ;;
  stop)
    systemctl --user stop agentboard
    echo "已停止"
    ;;
  status)
    systemctl --user status agentboard --no-pager | head -8
    ;;
  logs)
    tail -50 "$LOG"
    ;;
  host-expose)
    write_exposed_env
    start
    ip="$(cat "$REPO/.run/exposed-ip")"
    echo "已切换为 WSL IP 直连模式（不依赖 localhost 转发）"
    echo "Windows 浏览器访问: http://$ip:$CLIENT_PORT -> $(check_windows "http://$ip:$CLIENT_PORT")"
    ;;
  host-localhost)
    write_localhost_env
    start
    echo "已切回 localhost 转发模式"
    echo "Windows 浏览器访问: http://localhost:$CLIENT_PORT -> $(check_windows "http://localhost:$CLIENT_PORT")"
    ;;
  *)
    echo "用法: $0 {start|stop|status|logs|host-expose|host-localhost}"
    exit 1
    ;;
esac
