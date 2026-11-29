---
name: unity-hub-global
description: 在中国大陆/香港网络环境下把中国版 Unity Hub 换成真正的国际版，修复登录跳 id.unity.cn 的问题；并绕过 CDN 地域限制安装 Unity 6 等最新编辑器到指定磁盘。典型动机：国区账号（手机号绑定的邮箱账号）被 block 后，换新邮箱也绕不开手机号牵连，必须迁移到 id.unity.com 用国际邮箱账号登录。当用户提到「Unity Hub 国区/中国版」「登录跳到 id.unity.cn」「想用国际版 Unity Hub」「unity.cn 重定向」「Unity Hub 装成了中国版」「Unity 账号被 block / 换邮箱也没用」「装最新版 Unity / Unity 6」「编辑器不要装 C 盘」等时使用。涵盖：识别国区构建、绕过 Akamai 地域重定向、清理国区配置缓存、等长补丁 app.asar、Release API 查版本、自定义安装路径。
---

# Unity Hub 国际版替换与登录重定向修复

## 为什么必须换成国际版 Hub

Unity 在中国大陆/香港运营独立的国区体系（`unity.cn` / `unitychina.cn`），与国际体系（`unity.com` / `unity3d.com`）的账号、许可证、CDN 完全不互通。国区版 Hub 会把登录、许可证、编辑器下载全部指向 `*.unity.cn`；而国区账号体系有一个绕不开的死结：

- 国区体系常用**手机号**登录/绑定账号。手机号一旦登录过某个邮箱账号，两者就深度绑定。
- 账号被 block 之后，**换新邮箱重新注册也躲不开** —— 手机号与旧账号的绑定关系还在，新账号照样被牵连。
- 结论：留在国区体系里换任何账号都不是出路。唯一解法是整体切到国际体系 —— 装国际版 Hub，用 **id.unity.com 上的邮箱账号**登录，与手机号绑定彻底脱钩。

⚠️ 两套体系的资产不互通：迁移意味着在 id.unity.com 重新注册并激活 Personal 许可证（免费）。

### 真实案例（本 skill 作者亲身经历）

> 我们此前在国区体系申请了 **Unity 团队版**（付费订阅）并充值了费用。停止使用其服务后，对方**仍继续额外收取团队订阅费用**；未付费时，**团队所有成员的账号全部被封**，无法登录。哪怕明确说明已数月未使用 Unity 服务、要求撤出，也没有退出途径 —— **不给钱就不让用**。

这说明团队版订阅以团队为单位绑定在国区账号体系上，一旦产生纠纷，封禁是团队级的、波及所有成员。"留在国区再换个账号"不是选项。

本 skill 解决的就是这次迁移路上的三道技术坎：**下载被偷换、配置被污染、登录被重定向**。

## 关键事实（全部踩坑验证过）

1. **版本号无 `-cN` 后缀 ≠ 国际版**。曾从官方国际地址 `public-cdn.cloud.unity3d.com/hub/prod/UnityHubSetup.exe` 下载到 3.3.7（无后缀），安装后 `app.asar` 里却只有 `unitychina.cn` —— Akamai CDN 对大陆和香港 IP 返回 307，把安装包偷换成国区构建。
2. **香港出口的代理同样被重定向**。Unity 的地域规则覆盖中国大陆+香港（实测香港 IP 仍被 307）。日本/美国/新加坡等节点可用。
3. **国区构建的判定金标准**：对 `resources/app.asar` 执行 `grep -ao "public-cdn.cloud.unity[a-z0-9.]*"` —— 只出现 `unitychina.cn` 即国区，只出现 `unity3d.com` 即国际版。
4. **国区配置会持久化污染**：`%APPDATA%\UnityHub\cloudConfig.json`（`portal: id.unity.cn`、`identity: api.unity.cn`、`license: license.unity.cn`）。删掉后 Hub 会重新拉取，只要网络仍被重定向，就还会写回国区配置。
5. **官方本地覆盖不够用**：`C:\ProgramData\Unity\config\services-config.json`（GlobalMachineSettings）只能覆盖许可证相关项，覆盖不了 portal/identity。
6. **拉取失败会回退内置默认**：CloudConfig 拉取 404/失败时，Hub 记日志 `Fallback to default data`，改用编译进 app.asar 的国际版默认配置 —— 这就是补丁方案的原理。
7. **asar 补丁必须等长替换**：asar 内部用字节偏移定位文件，替换字符串哪怕长 2 字节也会全部错位损坏。用 Latin-1（codepage 28591）做字节↔字符无损转换后再 `.Replace()`。
8. **Program Files 写入需管理员权限**。NSIS 安装器（`UnityHubSetup.exe /S /allusers`）自带 manifest 会自提权弹 UAC；脚本直接写 `app.asar` 需 `-Verb RunAs`。
9. **Wayback Machine 存档可信**：`https://web.archive.org/web/<ts>id_/<url>`（`id_` 取原始字节）+ `Get-AuthenticodeSignature` 验证签发者为 `Unity Technologies SF`（美国总部），即可确认是官方原包。Hub 安装包有历史快照。
10. **Unity 6+ 完全不在国区体系**：被 307 后拿到的国区 releases 列表最高只有 2022.3.x；`download.unitychina.cn` 上 Unity 6 安装包 404；Wayback 也没存过编辑器安装包。装 Unity 6 必须经日本/美国/新加坡出口代理下载（香港出口仍被重定向）。
11. **Unity Release API 不受地域重定向**：`https://services.api.unity.com/unity/editor/release/v1/releases` 大陆 IP 可直连查询，返回最新版本、changeset、官方直链和 `downloadSize`。
12. **Hub 配置文件格式（大坑）**：`%APPDATA%\UnityHub\` 下的 `secondaryInstallPath.json`、`secondaryDownloadLocation.json` 由 electron-json-storage 读取，**整个文件必须是一个合法 JSON 值**（裸 JSON 字符串，如 `"A:\\Unity\\Hub\\Editor"`）。用 shell printf/heredoc 写极易被反斜杠转义折叠成非法 JSON，Hub 报 `Invalid data` 并把配置重置为空。**这类配置一律用文件写入工具（Write/Edit）写**。
13. **编辑器发现机制**：Hub 扫描两个目录并合并 —— 固定默认路径 `C:\Program Files\Unity\Hub\Editor` + `secondaryInstallPath` 指定的自定义路径；`editors.json` 只存「手动定位」的编辑器，与扫描无关。自定义路径配置正确后，新装的编辑器放进去即被识别。

## 操作流程

### 第一步：识别当前安装

```powershell
# 查注册表（-cN 后缀为国区版，但无后缀不一定是国际版）
Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
  Where-Object DisplayName -like 'Unity Hub*' |
  Select-Object DisplayName, DisplayVersion, UninstallString

# 金标准：看构建里的 CDN 域名
grep -ao "public-cdn.cloud.unity[a-z0-9.]*" "C:\Program Files\Unity Hub\resources\app.asar" | sort | uniq -c
```

### 第二步：卸载国区版

```powershell
Get-Process -Name 'Unity Hub' -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process 'C:\Program Files\Unity Hub\Uninstall Unity Hub.exe' -ArgumentList '/S','/allusers' -Wait
```

编辑器不受影响，`C:\Program Files\Unity\Hub\Editor\` 保留，国际版 Hub 会继续管理它们。

### 第三步：获取真正的国际版安装包

1. 直连国际 CDN 会被 307 偷换（大陆/香港 IP），改用 Wayback Machine 快照：
   ```
   https://web.archive.org/web/<时间戳>id_/https://public-cdn.cloud.unity3d.com/hub/prod/UnityHubSetup.exe
   ```
   快照查询：`https://archive.org/wayback/available?url=public-cdn.cloud.unity3d.com/hub/prod/UnityHubSetup.exe&timestamp=<yyyymmdd>`
2. 安装前验证 Authenticode 签名（Status=Valid，Signer 含 Unity Technologies SF）。
3. 静默安装：`UnityHubSetup.exe /S /allusers`。
4. 装完立即用第一步的金标准 grep 复查，构建内只允许出现 `unity3d.com`。

### 第四步：清理国区配置缓存

关闭 Hub 进程后，把国区版留下的缓存移入备份目录（不要直接删，便于回溯）：

```bash
mv "$APPDATA/UnityHub/cloudConfig.json" "$APPDATA/UnityHub/featureFlags.json" "$APPDATA/UnityHub/_cn_backup/"
```

### 第五步：判断是否需要补丁

启动 Hub，看日志 `%APPDATA%\UnityHub\logs\info-log.json`：

- `Cloud Config endpoint: https://public-cdn.cloud.unity3d.com/config/production` 且拉取成功 → 不需要补丁。
- 拉取结果仍含 `unity.cn`（说明被 307 重定向）→ 进入第六步。

### 第六步：app.asar 等长补丁（强制回退国际版默认配置）

原理：把配置拉取 URL 改成必 404 的路径，触发 Hub 的 fallback-to-default 逻辑。**必须等长替换**：

```
旧: https://public-cdn.cloud.unity3d.com/config/
新: https://public-cdn.cloud.unity3d.com/confx4/     # 等长，43 字符
```

补丁脚本（自动备份为 `app.asar.intl-backup`，需管理员运行；仓库内同名文件 `apply-patch.ps1`）：

```powershell
$p = 'C:\Program Files\Unity Hub\resources\app.asar'
$backup = "$p.intl-backup"
if (-not (Test-Path $backup)) { Copy-Item -LiteralPath $p -Destination $backup -Force }
$enc = [System.Text.Encoding]::GetEncoding(28591)  # Latin-1 无损
$bytes = [System.IO.File]::ReadAllBytes($p)
$s = $enc.GetString($bytes)
$old = 'https://public-cdn.cloud.unity3d.com/config/'
$new = 'https://public-cdn.cloud.unity3d.com/confx4/'
if ($old.Length -ne $new.Length) { throw 'length mismatch!' }
$count = ([regex]::Matches($s, [regex]::Escape($old))).Count
[System.IO.File]::WriteAllBytes($p, $enc.GetBytes($s.Replace($old, $new)))
Write-Output "replaced $count occurrences"
```

以管理员运行：

```powershell
Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','<脚本路径>'
```

### 第七步：验证

1. 日志出现 `Cloud Config endpoint: .../confx4/production` → `Fallback to default data`。
2. 日志中 grep `id.unity.cn` / `api.unity.cn` / `license.unity.cn` 应为零结果。
3. `%APPDATA%\UnityHub\cloudConfig.json` 不应存在（或内容为国际端点）。
4. 点「登录」，浏览器应打开 `id.unity.com`。

## 扩展：安装最新编辑器到自定义磁盘（以 Unity 6 为例）

### 查最新版本

不要用 Hub 内置的 releases 列表 —— 它被地域重定向成了国区列表，没有 Unity 6。改用 Release API（大陆 IP 直连可用）：

```bash
curl -s "https://services.api.unity.com/unity/editor/release/v1/releases?limit=6&order=RELEASE_DATE_DESC&stream=LTS&platform=WINDOWS&architecture=X86_64"
```

从结果取 `version`、官方直链 `downloads[0].url`（形如 `download.unity3d.com/download_unity/<changeset>/...`）和 `downloadSize.value`。

### 下载与校验

直链对大陆/香港 IP 会 302 到 `download.unitychina.cn`（Unity 6 在那儿不存在），**必须经日/美/新出口代理下载**。下载完成后双重校验：文件大小逐字节等于 `downloadSize.value`，且 `Get-AuthenticodeSignature` 为 Valid。

### 安装

NSIS 静默安装，`/D` 指定目录（必须放参数最后、不加引号、不带尾反斜杠），目录结构要落在 Hub 布局上（`<盘>:\Unity\Hub\Editor\<版本>\Editor\Unity.exe`）：

```powershell
Start-Process 'UnitySetup64-6000.3.29f1.exe' -ArgumentList '/S','/D=A:\Unity\Hub\Editor\6000.3.29f1' -Wait
```

### 指定 Hub 的安装/下载路径（大软件不装 C 盘）

用 Write 工具写这两个文件（合法 JSON 裸字符串，注意 `\\` 转义）：

- `%APPDATA%\UnityHub\secondaryInstallPath.json` → `"A:\\Unity\\Hub\\Editor"`
- `%APPDATA%\UnityHub\secondaryDownloadLocation.json` → 同上

重启 Hub 后看日志：出现 `Installer:ReleaseFileIO read <目标盘>:\...\modules.json` 且没有 `customInstallLocation` 报错，即为成功；编辑器会出现在 Installs 页。

## 维护注意

- **Hub 自动升级会覆盖 app.asar**。升级后若又跳国区，重跑补丁脚本即可（脚本自带备份保护）。
- 版本号永远不可信，以 `app.asar` 的域名 grep 为准。
- 补丁与干净网络环境共存无冲突：有日/美/新节点时即使不打补丁也能正常工作，补丁面向「只有香港节点/无代理」的场景。

## 环境适配提示

- Git Bash 双引号里 `$_` 会被 shell 吃掉，printf 的 `\\\\` 会被折叠 —— 复杂 PowerShell 逻辑一律写成 `.ps1` 文件再 `powershell -File` 执行；JSON 配置一律用文件写入工具写。
- 大文件（130MB+ 的 app.asar）字节级搜索替换，在 PS 5.1 里用 Latin-1 整读整写最快；不要用 ASCII 编码读二进制（>127 的字节会变 `?`，文件即损坏）。
