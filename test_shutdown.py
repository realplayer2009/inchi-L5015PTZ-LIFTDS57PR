#!/usr/bin/env python3
"""测试 shutdown 接口"""

import requests
import time

api_url = "http://192.168.25.88:50278"

print("=" * 70)
print("测试 /shutdown 接口")
print("=" * 70)

# 1. 查看当前状态
print("\n【步骤1】查看当前电机状态:")
try:
    resp = requests.get(f"{api_url}/get_status", timeout=2)
    if resp.status_code == 200 and resp.json().get("success"):
        data = resp.json()
        print(f"  ✓ YAW: {data['yaw_angle']:.2f}° (温度: {data['yaw_temperature']}℃)")
        print(f"  ✓ PITCH: {data['pitch_angle']:.2f}° (温度: {data['pitch_temperature']}℃)")
    else:
        print(f"  ✗ 无法读取状态: {resp.json()}")
except Exception as e:
    print(f"  ✗ 请求异常: {e}")

# 2. 发送shutdown命令
print("\n【步骤2】发送 POST /shutdown 命令:")
try:
    resp = requests.post(f"{api_url}/shutdown", timeout=2)
    print(f"  响应状态码: {resp.status_code}")
    print(f"  响应内容: {resp.json()}")
except Exception as e:
    print(f"  ✗ 请求异常: {e}")

# 3. 等待2秒
print("\n【步骤3】等待2秒让电机关闭...")
time.sleep(2)

# 4. 尝试读取状态
print("\n【步骤4】尝试读取电机状态（关闭后）:")
try:
    resp = requests.get(f"{api_url}/get_status", timeout=2)
    if resp.status_code == 200:
        data = resp.json()
        if data.get("success"):
            print(f"  ✓ 状态读取成功（电机可能在缓冲中）:")
            print(f"    YAW: {data['yaw_angle']:.2f}° (温度: {data['yaw_temperature']}℃)")
            print(f"    PITCH: {data['pitch_angle']:.2f}° (温度: {data['pitch_temperature']}℃)")
        else:
            print(f"  ✗ 读取失败: {data.get('error')}")
    else:
        print(f"  ✗ HTTP错误: {resp.status_code}")
except Exception as e:
    print(f"  ✗ 请求异常: {e}")

# 5. 检查健康状态
print("\n【步骤5】检查API健康状态:")
try:
    resp = requests.get(f"{api_url}/health", timeout=2)
    print(f"  响应: {resp.json()}")
except Exception as e:
    print(f"  ✗ 请求异常: {e}")

# 6. 重新启动电机（发送一个新位置命令）
print("\n【步骤6】重新启动电机（发送新位置命令）:")
try:
    resp = requests.post(f"{api_url}/set_position", 
                        json={"yaw": 0.0, "pitch": 0.0},
                        timeout=2)
    print(f"  响应: {resp.json()}")
except Exception as e:
    print(f"  ✗ 请求异常: {e}")

print("\n" + "=" * 70)
print("shutdown 测试完成")
print("=" * 70)
