# 选项 6 端点测试说明

## 问题描述

选择菜单选项 6（配置节点与测速）时，会提示：
```
All endpoints are unreachable. Please check your network, proxy, or endpoint address.
```

## 原因分析

这**不是代码错误**，而是端点配置问题：

1. 当前配置的端点 `https://crs.aiok.run/openai/v1` 返回 404
2. 说明该服务尚未部署或路径不正确

## 解决方案

### 方案 1：更新端点配置

编辑 `scripts/data/built_in_nodes.json`，将端点改为可用的地址：

```json
[
  {
    "id": "primary",
    "displayName": "Primary Node",
    "baseURL": "https://你的实际端点地址/v1",
    "healthcheckPath": "/chat/completions",
    "supportsAuthValidation": true,
    "isDefault": true
  }
]
```

### 方案 2：跳过端点测试

如果你知道端点地址但暂时无法访问，可以使用选项 7（手动添加配置）：

1. 选择 `7` - 手动添加配置
2. 输入配置目录（如 `~/.codex`）
3. 手动输入端点地址
4. 输入 API Key

### 方案 3：使用一键速通

选项 1（一键速通）会自动处理端点测试失败的情况。

## 端点要求

一个有效的端点需要：

1. **可访问性**：网络可达
2. **正确的路径**：
   - baseURL: `https://your-domain.com/v1` 或 `https://your-domain.com/openai/v1`
   - healthcheckPath: `/chat/completions` 或 `/models`
3. **返回正确的状态码**：
   - 200 OK（有 API Key）
   - 401 Unauthorized（无 API Key，但端点存在）
   - 不应该是 404 Not Found

## 测试端点

手动测试端点是否可用：

```bash
# 测试健康检查端点
curl -I https://your-endpoint.com/v1/chat/completions

# 应该返回 200 或 401，而不是 404
```

## 当前端点状态

- `https://crs.aiok.run/openai/v1` - ❌ 返回 404（未部署或路径错误）

## 建议

1. 确认 `crs.aiok.run` 服务是否已部署
2. 确认正确的 API 路径
3. 或者使用其他可用的端点地址
4. 在端点部署完成前，可以使用选项 7 手动配置
