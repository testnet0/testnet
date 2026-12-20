---
title: Notifications
description: Notification center configuration and management
---

# Notification Center

TestNet provides seven notification channels: in-app notifications, email, Webhook, Telegram, DingTalk, Feishu (Lark), and WeCom (Enterprise WeChat), helping you stay informed about task execution status and system events.

## In-App Notifications

![Message center & notification list](/screenshots/notification.png)

Click the 🔔 bell icon in the top navigation bar:

- **Unread badge**: Shows the current unread notification count
- **Notification list**: Displays recent notification records
- **Mark as read**: Click a single notification or "Mark All Read"
- **View all**: Navigate to the notification management page for the full history

### Notification Types

| Type | Event | Description |
|------|-------|-------------|
| ✅ **New Asset** | `NEW_ASSET` | Workflow discovers a new asset |
| ⚠️ **New Vulnerability** | `NEW_VUL` | Scan discovers a new vulnerability |
| 🔴 **Node Offline** | `NODE_OFFLINE` | Scanning node heartbeat timeout |
| 🟡 **Node Version Outdated** | `NODE_VERSION_OUTDATED` | Scanning node version is older than the latest server release |
| ❌ **Task Failed** | `TASK_FAILED` | Task execution failure |
| ✅ **Task Completed** | `TASK_COMPLETED` | Task execution completed successfully |
| ❌ **Workflow Failed** | `WORKFLOW_FAILED` | Workflow run failure |
| ✅ **Workflow Completed** | `WORKFLOW_COMPLETED` | Workflow run completed successfully |
| ❌ **Test Failed** | `TEST_FAILED` | Test case execution failure |
| ✅ **Test Completed** | `TEST_COMPLETED` | Test case execution completed |
| ✅ **Retest Completed** | `RETEST_COMPLETED` | Vulnerability retest execution completed |
| ✅ **Retest Confirmed Fixed** | `RETEST_FIXED` | Retest confirms the vulnerability has been fixed |
| 🔴 **Retest Confirmed Reproducible** | `RETEST_REPRODUCED` | Retest confirms the vulnerability is still reproducible |

### System Alerts (Real-time WebSocket Push)

High-priority alerts (node offline, task failure, workflow failure, etc.) appear as real-time pop-up notices in the top-right corner.

---

## Configure Email Notifications

### Set Up Email Server

1. Go to **"System"** → **"System Config"** → **"Email Configuration"**
2. Fill in the SMTP configuration:
   - **SMTP Server**: e.g., `smtp.gmail.com`
   - **Port**: `465` (SSL) or `587` (TLS)
   - **Sender Email**: Email address for sending notifications
   - **Username/Password**: SMTP authentication credentials
3. Click **"Test Send"** to verify configuration
4. Save

### Configure Notification Rules

Notification rules are configured under **"Asset Management" → "Asset Config" → "Notification Rules"** (reuses the asset configuration system, `configType=NOTIFICATION`):

1. Go to **"Asset Management"** → **"Asset Config"** → **"Notification Rules"**
2. Click **"New"** to create a notification rule
3. Configure:
   - **Trigger Events**: Workflow complete, task failed, node offline, etc.
   - **Channel**: Email
   - **Recipients**: Select users or enter email addresses manually
4. Save

---

## Configure Webhook Notifications

Webhooks can push notifications to WeCom (Enterprise WeChat), DingTalk, Lark, custom systems, and more.

### Set Up Webhook

1. Go to **"Asset Management"** → **"Asset Config"** → **"Notification Rules"**
2. Click **"New"** to create a notification rule
3. Select **"Webhook"** as the notification channel
4. Enter the Webhook URL
5. Select trigger events
6. Save

### Common Webhook Examples

::: code-group

```text [DingTalk]
https://oapi.dingtalk.com/robot/send?access_token=YOUR_TOKEN
```

```text [Lark (Feishu)]
https://open.feishu.cn/open-apis/bot/v2/hook/YOUR_TOKEN
```

```text [WeCom]
https://qyapi.weixin.qq.com/cgi-bin/webhook/send?key=YOUR_KEY
```

:::

### Configure Telegram / DingTalk / Feishu / WeCom Notifications

In addition to generic Webhooks, TestNet provides first-class integrations for enterprise IM and messaging platforms:

- **DingTalk**: Enter the DingTalk custom robot Webhook URL. If signature verification is enabled on the robot, provide the signing Secret (starts with `SEC`). Optionally specify comma-separated mobile numbers (`@Mobile Numbers`) to mention specific team members.
- **Feishu (Lark)**: Enter the Feishu custom robot Webhook URL. If signature verification is enabled on the robot, provide the signing Secret.
- **Telegram**: Provide the Telegram Bot Token (e.g., `123456:ABC-DEF1234...`) and the target Chat ID (numeric; groups and supergroups include a leading minus sign, e.g., `-1001234567890`). Multiple Chat IDs can be separated by commas.
- **WeCom (Enterprise WeChat)**: Enter the group robot Webhook URL (`https://qyapi.weixin.qq.com/cgi-bin/webhook/send?key=...`). A global default can also be set via the system-level `notification.wecom.webhookUrl` configuration.

The available channel list is loaded dynamically by the notification rule form via `GET /api/v1/notifications/channels` (falling back to a static catalog if unavailable).

---

## Notification History

Open the **"Message Center"** top-level menu (`/notification`) in the **"System"** group to view all historical notifications:

- Filter by type (new asset, new vulnerability, node offline, etc.)
- Filter by date range
- View notification details and read status (with mark-as-read support)
- Delete individual historical notifications

---

## Related Documentation

- [System Config](/en/system/config) — SMTP mail server setup
- [Asset Tagging & Smart Rules](/en/assets/rules) — where notification rules are configured
