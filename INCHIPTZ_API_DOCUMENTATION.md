# InchiPTZ API Server

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Python](https://img.shields.io/badge/python-3.7%2B-blue.svg)](https://www.python.org/)

InchiPTZ 是一个基于 Flask 的 REST API 服务器，用于控制双轴（YAW/PITCH）云台电机系统。系统通过 RS485 Modbus TCP 协议与电机控制器通信，提供简洁的 HTTP 接口用于位置控制、状态查询和电机管理。

## 📋 目录

- [功能特性](#功能特性)
- [系统架构](#系统架构)
- [API 文档](#api-文档)
- [配置说明](#配置说明)
- [故障排除](#故障排除)

## ✨ 功能特性

### 核心功能
- **双轴位置控制**: 精确控制 YAW（旋转）和 PITCH（俯仰）电机位置
- **实时状态监控**: 500ms 轮询周期，实时获取电机角度和温度
- **角度限制保护**: 可配置的角度范围限制，防止机械碰撞
- **电机安全管理**: 支持紧急停止和关闭指令
- **健康检查**: 监控服务和串口连接状态

### 技术特性
- RESTful API 设计，JSON 数据格式
- 异步监控线程，不阻塞 API 响应
- 分离的操作日志和错误日志
- 日志自动轮转（1MB 大小限制）
- Systemd 服务集成
- Debian 包自动化部署

## 🏗️ 系统架构

```
┌─────────────────┐
│   HTTP Client   │  (Web/App/脚本)
└────────┬────────┘
         │ HTTP/JSON
         ▼
┌─────────────────────────────────┐
│   Flask API Server (Port 50278) │
│   - /set_position               │
│   - /get_status                 │
│   - /stop, /shutdown            │
│   - /health                     │
└────────┬────────────────────────┘
         │ PTZ Controller
         ▼
┌─────────────────────────────────┐
│   RS485Comm (Protocol V4.3)     │
│   - 0x94: 读取角度              │
│   - 0xA4: 位置控制              │
│   - 0xCD: 广播指令              │
└────────┬────────────────────────┘
         │ Modbus TCP
         ▼
┌─────────────────────────────────┐
│   Motor Controller              │
│   (192.168.25.78:502)           │
│   - YAW Motor (ID=1)            │
│   - PITCH Motor (ID=2)          │
└─────────────────────────────────┘
```

## ⚙️ 配置说明

### 基础信息
- **Base URL**: `http://<server-ip>:50278`
- **Content-Type**: `application/json`
- **认证**: 无（建议在生产环境添加）

### API 端点

#### 1. 设置 PTZ 位置
设置云台的旋转（YAW）和俯仰（PITCH）角度。

**请求**
```http
POST /set_position
Content-Type: application/json

{
  "yaw": 45.5,
  "pitch": -12.0
}
```

**参数说明**
| 参数 | 类型 | 必需 | 说明 | 范围 |
|------|------|------|------|------|
| yaw | float | 是 | 旋转角度（度） | -85° ~ 85° |
| pitch | float | 是 | 俯仰角度（度） | -10° ~ 85° |

**成功响应**
```json
{
  "success": true
}
```

**错误响应**
```json
{
  "success": false,
  "error": "旋转角度超出范围，允许范围：-85° 到 85°",
  "code": 400
}
```

**状态码**
- `200`: 设置成功
- `400`: 参数错误（缺少参数、类型错误、超出范围）
- `500`: 串口通信失败或服务器错误

**示例**
```bash
# 使用 curl
curl -X POST http://192.168.25.88:50278/set_position \
  -H "Content-Type: application/json" \
  -d '{"yaw": 30, "pitch": 15}'

# 使用 Python requests
import requests
response = requests.post('http://192.168.25.88:50278/set_position', 
                        json={'yaw': 30, 'pitch': 15})
print(response.json())
```

---

#### 2. 获取 PTZ 状态
获取当前电机的角度和温度信息（从缓存读取，500ms 更新周期）。

**请求**
```http
GET /get_status
```

**成功响应**
```json
{
  "success": true,
  "yaw_angle": 45.23,
  "pitch_angle": -12.15,
  "yaw_temperature": 38,
  "pitch_temperature": 41
}
```

**字段说明**
| 字段 | 类型 | 说明 |
|------|------|------|
| success | boolean | 操作是否成功 |
| yaw_angle | float | YAW 电机当前角度（度） |
| pitch_angle | float | PITCH 电机当前角度（度） |
| yaw_temperature | int | YAW 电机温度（℃） |
| pitch_temperature | int | PITCH 电机温度（℃） |

**错误响应**
```json
{
  "success": false,
  "error": "无法读取电机状态数据",
  "code": 500
}
```

**示例**
```bash
# 使用 curl
curl http://192.168.25.88:50278/get_status

# 使用 Python
import requests
status = requests.get('http://192.168.25.88:50278/get_status').json()
print(f"YAW: {status['yaw_angle']}°, PITCH: {status['pitch_angle']}°")
print(f"温度: YAW={status['yaw_temperature']}℃, PITCH={status['pitch_temperature']}℃")
```

---

#### 3. 停止所有电机
立即停止所有电机的运动（广播指令 0xCD，数据 0x81）。

**请求**
```http
POST /stop
```

**成功响应**
```json
{
  "success": true
}
```

**错误响应**
```json
{
  "success": false,
  "error": "串口通信失败，请检查设备连接",
  "code": 500
}
```

**示例**
```bash
curl -X POST http://192.168.25.88:50278/stop
```

---

#### 4. 关闭所有电机
关闭所有电机的电源（广播指令 0xCD，数据 0x80）。

**请求**
```http
POST /shutdown
```

**成功响应**
```json
{
  "success": true
}
```

**示例**
```bash
curl -X POST http://192.168.25.88:50278/shutdown
```

---

#### 5. 健康检查
检查 API 服务和串口连接状态。

**请求**
```http
GET /health
```

**响应**
```json
{
  "healthy": true,
  "serial_connected": true
}
```

**字段说明**
| 字段 | 类型 | 说明 |
|------|------|------|
| healthy | boolean | API 服务是否正常 |
| serial_connected | boolean | 串口连接是否正常 |

**示例**
```bash
curl http://192.168.25.88:50278/health
```

## ⚙️ 配置说明

### 命令行参数

```bash
python3 api_server.py [选项]
```

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `--port` | `192.168.25.78:502` | Modbus TCP 地址或串口设备路径 |
| `--yaw-id` | `1` | YAW 电机 Modbus 设备 ID |
| `--pitch-id` | `2` | PITCH 电机 Modbus 设备 ID |
| `--host` | `127.0.0.1` | API 监听地址（`0.0.0.0` 监听所有接口） |
| `--port-num` | `50278` | API 监听端口 |

**示例**
```bash
# TCP 连接（默认）
python3 api_server.py --port 192.168.25.78:502 --host 0.0.0.0

# 串口连接
python3 api_server.py --port /dev/ttyUSB0 --host 0.0.0.0

# Windows 串口
python3 api_server.py --port COM3 --host 0.0.0.0
```

### 角度限制配置

编辑 `api_server.py` 文件：
```python
# 角度限制配置
YAW_MIN = -85.0    # YAW 最小角度
YAW_MAX = 85.0     # YAW 最大角度
PITCH_MIN = -10.0  # PITCH 最小角度
PITCH_MAX = 85.0   # PITCH 最大角度
```

### Systemd 服务配置

编辑 `/etc/systemd/system/inchiptz.service`：
```ini
[Unit]
Description=InchiPTZ Motor Control API Server
After=network.target

[Service]
Type=simple
User=rpdzkj
WorkingDirectory=/usr/share/inchiptz
ExecStart=/usr/bin/python3 /usr/share/inchiptz/api_server.py \
  --port 192.168.25.78:502 \
  --yaw-id 1 \
  --pitch-id 2 \
  --host 0.0.0.0 \
  --port-num 50278
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

重新加载并重启：
```bash
sudo systemctl daemon-reload
sudo systemctl restart inchiptz
```

##  故障排除

### 常见问题

#### 1. 服务无法启动 - 找不到 Flask
**症状**
```
ModuleNotFoundError: No module named 'flask'
```

**解决方案**
```bash
# 检查 Python 依赖
python3 -c "import flask, serial, pymodbus"

# 安装缺失的包
sudo pip3 install flask pyserial pymodbus

# 如果遇到 externally-managed-environment 错误
sudo pip3 install flask pyserial pymodbus --break-system-packages
```

#### 2. 串口通信失败
**症状**
```json
{"success": false, "error": "串口通信失败，请检查设备连接"}
```

**检查清单**
```bash
# 1. 检查网络连接（TCP 模式）
ping 192.168.25.78
telnet 192.168.25.78 502

# 2. 检查服务日志
sudo journalctl -u inchiptz -n 50

# 3. 测试通信
python3 -c "
from pymodbus.client.sync import ModbusTcpClient
client = ModbusTcpClient('192.168.25.78', port=502)
print('Connected:', client.connect())
"
```

#### 3. 角度超出范围
**症状**
```json
{"success": false, "error": "旋转角度超出范围，允许范围：-85° 到 85°"}
```

**解决方案**
- 检查发送的角度值是否在允许范围内
- 修改 `api_server.py` 中的角度限制配置

#### 4. 串口通信超时

```bash
# 查看实时操作日志
tail -f /var/log/inchiptz/operation.log

# 查看错误日志
tail -f /var/log/inchiptz/error.log

# 过滤串口错误
sudo journalctl -u inchiptz | grep -i "serial\|error"

# 查看服务重启记录
sudo journalctl -u inchiptz | grep "Started\|Stopped"
```

### 性能调优

```bash
# 1. 调整监控轮询间隔（在 api_server.py 的 init_ptz_controller()）
ptz_controller.start_monitoring(interval_ms=500)  # 改为 1000 降低 CPU 使用

# 2. 限制日志大小（在 setup_logging()）
RotatingFileHandler(OPERATION_LOG, maxBytes=1048576, backupCount=3)

# 3. 使用生产级 WSGI 服务器
pip install gunicorn
gunicorn -w 4 -b 0.0.0.0:50278 api_server:app
```

## 📞 支持与反馈

- **Issues**: [GitHub Issues](https://github.com/realplayer2009/inchi-L5015PTZ-LIFTDS57PR/issues)
- **Email**: [Your Email]
- **文档**: [项目 Wiki](https://github.com/realplayer2009/inchi-L5015PTZ-LIFTDS57PR/wiki)

## 📄 许可证

本项目采用 MIT 许可证 - 详见 [LICENSE](LICENSE) 文件

## 🙏 致谢

- Flask Web Framework
- pyModbus Library
- Python Serial Library
