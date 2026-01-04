#!/bin/bash
# remote_build.sh - 在远程服务器上构建并安装 deb 包

set -e

REMOTE_USER="rpdzkj"
REMOTE_HOST="192.168.25.88"
PACKAGE_NAME="inchiptz"

echo "======================================"
echo "远程构建和部署 ${PACKAGE_NAME}"
echo "目标服务器: ${REMOTE_HOST}"
echo "======================================"

# 检查并配置 sudo 免密（首次运行可能需要手动输入密码）
echo "0. 配置 sudo 免密（如需要）..."
ssh -t ${REMOTE_USER}@${REMOTE_HOST} "echo '${REMOTE_USER} ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/${REMOTE_USER} > /dev/null 2>&1 && sudo chmod 0440 /etc/sudoers.d/${REMOTE_USER} || true"

# 创建临时目录
TEMP_DIR="/tmp/${PACKAGE_NAME}_build_$$"

echo "1. 上传源文件到服务器..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "mkdir -p ${TEMP_DIR}"

# 上传必要文件
scp -r debian ${REMOTE_USER}@${REMOTE_HOST}:${TEMP_DIR}/
scp api_server.py ptz_controller.py lift_motor.py rs485_comm.py proto_v43.py \
    ${REMOTE_USER}@${REMOTE_HOST}:${TEMP_DIR}/
scp build_deb.sh ${REMOTE_USER}@${REMOTE_HOST}:${TEMP_DIR}/

echo "2. 在服务器上构建 deb 包..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "cd ${TEMP_DIR} && bash build_deb.sh"

echo "3. 停止旧服务（如果存在）..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo systemctl stop ${PACKAGE_NAME} 2>/dev/null || true"

echo "4. 强制清理旧包状态..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo rm -f /var/lib/dpkg/info/${PACKAGE_NAME}.* 2>/dev/null || true"
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo dpkg --remove --force-remove-reinstreq ${PACKAGE_NAME} 2>/dev/null || true"

echo "5. 安装新版本..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo dpkg -i ${TEMP_DIR}/${PACKAGE_NAME}_*.deb"

echo "6. 修复依赖..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo apt-get install -f -y"

echo "7. 启动服务..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo systemctl start ${PACKAGE_NAME}"
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo systemctl enable ${PACKAGE_NAME}"

echo "8. 检查服务状态..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "sudo systemctl status ${PACKAGE_NAME}"

echo "9. 清理临时文件..."
ssh ${REMOTE_USER}@${REMOTE_HOST} "rm -rf ${TEMP_DIR}"

echo ""
echo "======================================"
echo "部署完成！"
echo "======================================"
echo ""
echo "测试命令:"
echo "  curl http://${REMOTE_HOST}:50278/health"
echo ""
