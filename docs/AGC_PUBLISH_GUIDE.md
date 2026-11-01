# PlanetX 元服务 — 上架 AGC 操作指引

> 当前状态：代码已通过编译 ✅ | 隐私链接+混淆已就绪 | 等待 AGC 证书 / 隐私托管 / Account Kit

### 提审缺口优先级

| 优先级 | 项 | 谁做 |
|--------|----|------|
| P0 | Release 签名证书填入 signingConfigs | 你（AGC） |
| P0 | AGC 托管隐私声明 + privacyManager | 你 + 代码集成 |
| P0 | 华为账号 Account Kit（主登录） | 你开 Client ID + 代码集成 |
| ✅ | 隐私/条款可点击链接 | 已完成 → genz.ltd |
| ✅ | Release 混淆 + remove-log | 已完成 |
| P2 | 截图 / 描述 / 多密度图标 | 提审材料 |

---

## 1️⃣ AGC 控制台

1. 打开 [AGC 控制台](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html)
2. 找到应用 `com.atomicservice.6917610254966174056`
3. **确认**：应用类型 → **元服务 = 是**（必须勾选）
4. 进入「证书管理」：
   - 新建 **Release** 证书
   - 下载 `.p12`（密钥库）+ 记下 **storePassword / keyPassword / keyAlias**
   - 下载 `.cer`（证书）+ `.p7b`（Profile）
5. 将 3 个文件放入项目 `signing/` 目录

---

## 2️⃣ 签名配置

打开 `build-profile.json5`，将 `signingConfigs[0].material` 改为实际值：

```json5
"material": {
  "certpath": "./signing/你的文件名.cer",
  "storeFile": "./signing/你的文件名.p12",
  "storePassword": "你的 storePassword",
  "keyAlias": "你的 keyAlias",
  "keyPassword": "你的 keyPassword",
  "profile": "./signing/你的文件名.p7b",
  "signAlg": "SHA256withECDSA"
}
```

> ⚠️ 在 DevEco Studio 中：File → Project Structure → Signing Configs → **取消勾选** "Automatically generate signature"

---

## 3️⃣ 资源检查清单

| 资源 | 要求 | 当前状态 |
|------|------|---------|
| 应用图标 | 512×512 PNG | ✅ 已生成 |
| 应用名称 | PlanetX | ✅ AppScope/string.json |
| 中文描述 | 元服务说明 | ✅ module.json5 |
| 隐私政策 URL | https://genz.ltd/legal/privacy.html | ✅ 可访问（原 planetx.ai 不可达已替换） |
| 服务条款 URL | https://genz.ltd/legal/terms.html | ✅ |
| deviceTypes | phone | ✅ 仅 phone |
| Release 混淆 | obfuscation.enable=true + remove-log | ✅ |
| 登录页隐私超链接 | Span → openLink | ✅ |

---

## 4️⃣ 页面裁剪

已移除 B 端管理页面，提审仅保留 C 端核心：

✅ Index（启动） | ✅ GamePage（测评） | ✅ HomePage（首页）
✅ LoginPage（登录） | ✅ ProfilePage（个人） | ✅ JobDetailPage（职位）
✅ ResumePage（简历） | ✅ AiChatPage（AI 对话）

❌ PartnerDashboardPage / CandidateListPage / JobManagePage / TestPage

---

## 5️⃣ 构建提审包

```bash
# 在项目根目录
./hvigorw assembleApp --mode project -p product=default -p buildMode=release --no-daemon
```

产物：`build/outputs/default/MyApplication-default-signed.app`

> 📦 **大小限制**：元服务 ≤ 10MB（当前未签 101KB，签名后预估 < 500KB ✅）

---

## 6️⃣ 备案（元服务必须）

AGC 控制台 → 我的应用 → 元服务备案 → 提交以下材料：
- 应用基本信息（已填）
- 隐私政策 URL
- ICP 备案号（如有）
- 元服务功能说明

---

## 7️⃣ 提审（发布审核）

AGC → 版本管理 → 新建版本：
1. 上传 signed `.app`
2. 上传截图（至少 3 张）+ 应用分类 + 年龄分级
3. **⚠️ 元服务勿勾选加密**
4. 提交审核

> 💡 推荐先「邀请测试」→ 内测通过 → 再全网提审

---

## 📋 当前可用命令

```bash
# 临时编译验证（绕过签名）
cd /Users/jason/DevEcoStudioProjects/MyApplication

# HAP 构建
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw assembleHap --mode module -p product=default -p module=entry@default --no-daemon

# APP 构建（需签名材料）
# 同上，将 assembleHap 换为 assembleApp
```
