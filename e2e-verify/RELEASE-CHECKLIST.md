# RELEASE-CHECKLIST — AGC 提审行动清单

> 适用范围：PlanetX（HarmonyOS 端，`AppScope/app.json5` bundleName 以工程实际为准）上架华为 AppGallery。
> 使用方式：按「关键路径」标注顺序推进；每项完成后勾选并把凭证/产物路径回填到本文档。
> 状态基准：2026-12-16（T015 建立）。当前工程为 **debug 签名**（`build-profile.json5` signingConfigs=default，指向 `~/.ohos/config/` 自动生成的调试证书），提审前必须完成 ③ 替换为发布证书。

---

## 关键路径总览（先看这里）

```
①App 备案（工信部）═════════════╗  ★关键路径，周期最长，立即启动
②软著申请 ══════════════════════╣  ★关键路径，与备案并行
                                 ║
③AGC 创建应用+发布证书/Profile ←═╝  依赖①分发许可证号（AGC 创建时填备案号）
④Account Kit 开通+证书指纹        依赖③（指纹来自发布证书）
⑤截图/描述/分级材料               可并行准备
⑥公网隐私政策 URL                 可并行准备（需公网部署）
⑧云端部署门禁 ════════════════════╗  ★提审硬门禁：注销 API 与配置接口
                                   ║   随 looma 云端上线后才能提审验证
⑦版本号规则（书面）+ 递增 ─────────╜→ 提审包组装（release 签名 HAP）→ AGC 提交审核
```

---

## ① App 备案（工信部）★关键路径

- **【操作入口】** 工信部「App 备案系统」（通过主机接入商/云服务商控制台进入，如华为云备案平台）；企业主体需营业执照、法人信息、App 负责人信息。
- **【前置依赖】** 无（可与软著并行，建议最先启动，周期最长）。
- **【预计周期】** 1–3 周（初审+通管局审核，各地不同）。
- **【验收标准】** 取得**备案号**（形如「粤ICP备XXXXXXXX号-XA」），并能在备案系统查询到本 App；备案主体与后续 AGC 开发者主体一致（华为账号实名主体须与备案主体一致或可提供授权关系，按 AGC 最新要求执行）。
- **【关键路径标志】** ★**是**——AGC 创建应用需填备案号，备案不通过则整条提审链路停摆。App 名称、bundleName、平台信息须与工程 `AppScope/app.json5` 一致后再提交备案，避免返工。

## ② 软件著作权申请 ★关键路径

- **【操作入口】** 中国版权保护中心（或靠谱代理）；材料含源代码前后各 30 页（每页 50 行）+ 软件说明书/操作手册。
- **【前置依赖】** 功能收口基本完成（当前 2026-12-16 客户端 9 个用户故事已收口，可开始整理材料）；App 名称/版本与 ① 备案信息一致。
- **【预计周期】** 自行办理 1–3 个月（普通排队）；加急代理 1–4 周（费用另计）。AGC 提审部分类目要求软著或承诺函，按提审类目要求决定是否等待证书。
- **【验收标准】** 取得《计算机软件著作权登记证书》，权利人=备案/开发者主体；证书上的软件名称、版本号与提审包一致。
- **【关键路径标志】** ★**是**（若提审类目硬性要求证书）——周期最长且不可压缩，立即启动；若类目仅要求承诺函，可降级为非关键路径，但建议仍尽早办理。

## ③ AGC 创建应用与发布证书 + Profile

- **【操作入口】** AppGallery Connect（https://developer.huawei.com/consumer/cn/service/josp/agc/index.html）→「我的项目」新建项目 → 添加 HarmonyOS 应用（填包名=工程 bundleName、应用名、①的备案号）→「HarmonyOS App/HarmonyOS 应用」页「证书、APP ID 与 Profile」。
- **【前置依赖】** ①备案号；AGC 开发者账号（企业认证完成）。
- **【预计周期】** 1–3 天（证书/Profile 即时生成；应用创建审核较快）。
- **【验收标准】** 拿到**发布证书（.cer）+ 发布 Profile（.p7b）+ 密钥库（.p12）**，且 Profile 类型为「发布（release）」、设备列表为空（发布 Profile 不绑定调试设备）。
- **【关键路径标志】** 是（提审包签名硬依赖）。
- **签名替换步骤（本工程）**：
  1. 发布材料放置路径（建议，与现 debug 材料并列）：`~/.ohos/config/release_PlanetX/`，内含 `upload.cer`（发布证书）、`release.p12`（密钥库）、`release.p7b`（发布 Profile）。
  2. 编辑根目录 `build-profile.json5` → `signingConfigs`：新增 `name: "release"` 配置块（`type: "HarmonyOS"`），`material` 各字段指向上述路径；`keyAlias` 用 AGC 申请证书时创建的别名；`keyPassword`/`storePassword` 用 DevEco Studio「Build > Generate Key and CSR / 签名配置」导入时生成的密文（勿手写明文）。
  3. 同文件 `products[0].signingConfig` 由 `"default"` 切换为 `"release"`（或在 AGC 打包时用 `--build-mode release` + 对应签名配置）。
  4. 执行 `devecocli build clean && devecocli build --build-mode release`，确认 `entry/build/default/outputs/default/entry-default-signed.hap` 为**发布 Profile 签名**（`SignHap` 任务无警告）。
  5. 提审包用该 HAP；替换后 debug 日常开发可切回 `default` 配置，勿删除。
- **注意**：当前 `build-profile.json5` 里的 `keyPassword/storePassword` 为本机 DevEco 加密串，仅对本机有效；证书指纹变化会触发 ④ 重配。

## ④ Account Kit 开通与证书指纹配置

- **【操作入口】** AGC → 项目 →「增长/帐号」或「API 权益」开通 Account Kit（华为账号登录）；「证书指纹」在 AGC 应用信息页填写。
- **【前置依赖】** ③发布证书（指纹从**发布**证书计算：`keytool -list -v -keystore release.p12` 或 DevEco 签名配置页直接复制 SHA256 指纹，去冒号）。
- **【预计周期】** 0.5–1 天（配置即时生效，需与 ③ 的指纹完全一致）。
- **【验收标准】** AGC 应用信息中的「证书指纹（SHA256）」与发布证书实际指纹一致；真机用**发布签名包**走一次华为账号登录（LoginPage 的 HuaweiID 按钮）拉起授权页并成功换 JWT。当前工程 `LoginPage.ets` 已接入 `authentication.HuaweiIDProvider`，配置错误时报错码 1001502003/1001500001 类（配置缺失/证书不匹配），可作为验收反例信号。
- **【关键路径标志】** 是（华为账号登录是本 App 唯一无密码登录方式之一；指纹错则真机必失败）。

## ⑤ 截图 / 描述 / 年龄分级材料

- **【操作入口】** AGC 应用信息页填写：应用简介、详细描述、关键词、截图（手机 2–5 张，建议母舰/问答/星途/我的四 Tab 代表页）、分类、内容分级问卷（IARC）。
- **【前置依赖】** 提审包 UI 收口完成（对应本仓 e2e-verify 四 Tab 走查结论）；截图须与实际版本一致。
- **【预计周期】** 1–2 天（含分级问卷）。
- **【验收标准】** AGC 信息完整度检查通过；截图来自发布签名真机（分辨率与目标设备匹配）；分级结论与「求职招聘」类目、无付费敏感内容相符。
- **【关键路径标志】** 否（材料型，可并行准备、随时补齐）。

## ⑥ 公网隐私政策 URL

- **【操作入口】** 公司官网/静态托管（须 HTTPS、中国大陆可访问）；文案以端内 `LegalConstants.ets` 隐私政策内容为基线脱敏出公网版。
- **【前置依赖】** 隐私政策内容定稿（端内版已在 T007 更新：注销路径=「我的-隐私与法务」端内一键注销）；需法务/业务确认第三方 SDK 清单（华为账号、Account Kit 等）与实际集成一致。
- **【预计周期】** 1–3 天（部署+核对）。
- **【验收标准】** URL 在 AGC 应用信息页可校验通过；内容覆盖：个人信息收集范围（登录凭据/简历文件/定位）、用途、注销途径（端内一键注销+说明）、第三方共享（华为账号 SDK）、联系方式；与端内 `LegalPage` 展示文本不冲突（端内为准的条款需一致）。
- **【关键路径标志】** 是（AGC 合规审核必查项；隐私政策与实际收集行为不符是常见驳回原因）。

## ⑦ 版本号递增规则（书面规则）

- **【操作入口】** 仓库规范，落于本文件；执行时改 `AppScope/app.json5`。
- **【前置依赖】** 无。
- **【预计周期】** 规则已书面化（见下），每次发版 5 分钟。
- **【验收标准】** 提审包的三个字段符合下述规则且较上一提审包严格递增。
- **【关键路径标志】** 否（但填错会直接被 AGC 拒收）。
- **规则（自 1.0.0 起）**：
  - `versionName`：语义化 `主.次.修订`（1.0.0 → 1.0.1 → 1.1.0 → 2.0.0）；提审被驳回但仅改元数据/文案可保持不变，任何代码改动后重新提审**必须递增修订位**。
  - `versionCode`：6 位数字 `主版本*1000000 + 次*10000 + 修订*100 + 构建序`，当前 1000002（=1.00.00 第 2 次构建）；只增不减，每次提审至少 +1，正式规则：`X*1000000 + Y*10000 + Z*100 + N`（N=同版本内构建序 0–99）。
  - `buildVersion`：AGC「版本号」辅助字段，与 versionCode 联动：`{versionName}.{N}`，当前 `1.0.0.1` 的简写形式「1」；每次提审递增，格式统一为纯数字串。
  - 改动位置：`AppScope/app.json5` 三字段一处改动，禁止在 `entry/` 模块内另配版本。

## ⑧ 云端部署门禁（提审硬门禁）

- **【操作入口】** 后端 looma 生产栈发布流程（`/Users/jason/Projects/looma-zervi`，云端 api.szbolent.com）。
- **【前置依赖】** 本特性新增的云端接口随生产发布：**注销 API**（`POST /v1/account/delete`，源码 `backend/src/thomas_core/routes/account_routes.py`，宿主注册 `src/app.py`）与**配置接口**（`GET/PUT /v1/app-config/jobfair`，源码 `backend/src/api/routes/app_config_routes.py`）。
- **【预计周期】** 随下一次 looma 云端发布（0.5 天验证）。
- **【验收标准】** 云端生产栈验证通过后才能提审：
  1. `POST /v1/account/delete`（带登录 JWT）返回 200 且账号进入删除流程；
  2. `GET /v1/app-config/jobfair` 返回 200（含或不含数据行均可，客户端 fail-safe：无行=专区隐藏，但**提审决策须明确专区显隐目标态**——若要展示须 PUT 配置）；
  3. 客户端 release 包在真机云模式下：注销闭环可用、专区显隐与配置一致。
- **【关键路径标志】** ★**是**——这两个接口不上云端，提审包的注销功能与招聘会专区开关即为死功能，审核实测会直接驳回；**此门禁未通过前不得提交审核**。
- 备忘：本地栈（localhost:5200/5300）接口契约已验证（T005/T010），云端复验走 `curl --resolve api.szbolent.com:443:106.52.73.17 ...`。
- **✅ 云端验证记录（2026-12-16）**：宿主 `5260799` + 核 `ad9448e` 双线部署后全链路实测通过——①一次性账号注册→`POST /v1/account/delete` 200 `{"ok":true,"deleted":true}`；②`GET /v1/app-config/jobfair` 200 fail-safe 默认隐藏；③注销后死 JWT 在核路由（compliance）与宿主路由（account/delete 重放）均 401；④原邮箱登录 `invalid_credentials`。期间发现并修复云端缺口：核进程（thomas-core 独立部署）缺 `_resolve_user` deleted_at 检查（thomas-core PR #5/`ad9448e` 直推 main + looma-zervi PIN 同步 `5260799`），修复前死 JWT 在核面路由 200。**剩余**：③条款后半（release 签名包真机云模式冒烟）待发布证书就绪后随 ③④ 一并执行。

---

## 提审前最终自查（打包时逐项勾选）

- [ ] ① 备案号已回填 AGC 应用信息
- [ ] ② 软著证书/承诺函就位（按类目要求）
- [ ] ③ 发布签名 HAP 生成成功（`devecocli build --build-mode release`，0 弃用告警，混淆生效）
- [ ] ④ 发布包真机华为账号登录成功
- [ ] ⑤ 截图/描述/分级与发布包 UI 一致
- [ ] ⑥ 隐私政策 URL 可访问且内容与端内一致
- [ ] ⑦ versionCode/versionName/buildVersion 已递增
- [ ] ⑧ 注销 API 与配置接口云端验证通过
- [ ] SMS 登录已隐藏（编译期 `LOGIN_SMS_ENABLED=false`，真机登录页无短信 Tab）
- [ ] 提审包不含 e2e-verify 观感级清单中的未实施改动
