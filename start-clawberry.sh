#!/bin/bash
# Clawberry 样例 UI 启动脚本
set -e
export PATH=/home/deepin/.local/nodejs_v24/bin:$PATH
cd /home/deepin/deepseek/workspace/Clawberry
# 固定使用 5174 端口（5173 被系统其他服务占用）
nohup setsid npm --prefix app run dev -- --port 5174 --strictPort > /home/deepin/deepseek/workspace/Clawberry/app-dev.log 2>&1 < /dev/null &
echo "Clawberry dev server started (PID $!)"
echo "Open: http://127.0.0.1:5174/?mode=sample"
