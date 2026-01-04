#!/bin/bash
# setup_ssh_key.sh - 配置SSH密钥免密登录

REMOTE_USER="rpdzkj"
REMOTE_HOST="192.168.25.88"

echo "======================================"
echo "配置SSH密钥免密登录"
echo "目标: ${REMOTE_USER}@${REMOTE_HOST}"
echo "======================================"
echo ""

# 检查本地是否有SSH密钥
if [ ! -f ~/.ssh/id_rsa.pub ]; then
    echo "本地没有SSH密钥，正在生成..."
    ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""
    echo "✓ SSH密钥已生成"
else
    echo "✓ 本地SSH密钥已存在"
fi

echo ""
echo "正在复制公钥到远程服务器..."
echo "（需要输入远程服务器密码）"
echo ""

ssh-copy-id ${REMOTE_USER}@${REMOTE_HOST}

echo ""
echo "======================================"
echo "配置完成！"
echo "======================================"
echo ""
echo "测试免密登录:"
echo "  ssh ${REMOTE_USER}@${REMOTE_HOST}"
echo ""
echo "现在可以运行部署脚本:"
echo "  bash remote_build.sh"
echo ""
