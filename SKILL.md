---
name: unity-hub-global
description: 在中国大陆/香港网络环境下把中国版 Unity Hub 换成真正的国际版，修复登录跳 id.unity.cn 的问题，以及安装/迁移 Unity 编辑器到指定磁盘、绕过 CDN 地域限制装 Unity 6。典型动机：国区账号（手机号绑定的邮箱账号）被 block 后，换新邮箱也绕不开手机号牵连，必须迁移到 id.unity.com 用国际邮箱账号登录。当用户提到「Unity Hub 国区/中国版」「登录跳到 id.unity.cn」「想用国际版 Unity Hub」「unity.cn 重定向」「Unity Hub 装成了中国版」「Unity 账号被 block / 换邮箱也没用」「装最新版 Unity / Unity 6」「编辑器迁到别的盘 / 不要装 C 盘」等时使用。涵盖：识别国区构建、绕过 Akamai 地域重定向、清理国区配置缓存、等长补丁 app.asar、Release API 查版本、编辑器迁移与自定义安装路径。
---

# Unity Hub 国际版替换与登录重定向修复

## 大背景：为什么必须换成国际版 Hub

Unity 的国区账号体系（id.unity.cn）和国际账号体系（id.unity.com）完全不互通。国区体系存在一个很难绕开的死结：

- 用户在国区体系里常用**手机号**登录/绑定账号。手机号一旦登录过某个邮箱账号，就与之深度绑定。
- 这个账号**被 block（封禁/限制）之后**，用户尝试**换一个新的邮箱**重新注册账号来规避 —— 但行不通：手机号与旧账号的绑定关系还在，新邮箱注册的账号依然会被识别/牵连。
- 结论：**只要还留在国区体系（id.unity.cn）里，手机号牵连问题就绕不开**。唯一的出路是切换到国际体系 —— 装国际版 Unity Hub，用 **id.unity.com 上的邮箱账号**登录，从此和手机号绑定关系彻底脱钩。

这就是本 skill 要解决的根本动机：不是简单的"换个版本"，而是**从国区账号体系整体迁移到国际账号体系**。技术上的三道坎（下载被偷换、配置被污染、登录被重定向，见下文）都是这个迁移路上的障碍。

⚠️ 注意：国区账号和国际账号的资产不互通 —— 国区账号里的许可证、云服务在 id.unity.com 上不存在；反之亦然。迁移意味着在 id.unity.com 用邮箱重新注册并激活 Personal 许可证。

### 真实案例（本 skill 作者亲身经历）

> 我们此前在国区体系申请了 **Unity 团队版**（付费订阅），并充值了一些费用。后来不再使用其服务，但对方**仍然继续额外收取团队订阅费用**；在未付费的情况下，**团队里所有人的账号都被封掉**，全部无法登录使用。哪怕我们明确说明已经几个月没有使用过 Unity 的服务、要求停止订阅，也**不给我方撤出的途径 —— 不给钱就不让用**，全员账号照样被锁。

这个案例说明了为什么"留在国区体系里再换个账号"不是选项：付费订阅关系绑定在国区账号体系上（且以团队为单位），一旦产生纠纷，封禁是团队级别的、波及所有成员。迁移到国际体系（id.unity.com 邮箱账号 + 国际版 Hub）是彻底脱离这套体系的方式。

## 背景：两套 Unity 体系

Unity 在中国大陆/香港地区运营独立的国区体系（unity.cn / unitychina.cn），与国际体系（unity.com / unity3d.com）账号、许可证、CDN 完全不互通。国区版 Hub 会把登录、许可证、编辑器下载全部指向 `*.unity.cn`。用户若持国际版账号，必须用国际版 Hub。

## 关键事实（踩坑验证过）

1. **版本号无 `-cN` 后缀 ≠ 国际版**。曾从官方国际地址 `public-cdn.cloud.unity3d.com/hub/prod/UnityHubSetup.exe` 下载到 3.3.7（无后缀），安装后 `app.asar` 里却只有 `unitychina.cn` —— Akamai CDN 对中国和香港 IP 返回 307，把安装包偷换成国区构建。
2. **香港出口的代理也会被 307**。Unity 的地域规则覆盖中国大陆+香港（实测 Akari 香港 IP 仍被重定向）。日本/美国/新加坡等节点可用。
3. **国区版构建的判定金标准**：对 `resources/app.asar` 执行 `grep -ao "public-cdn.cloud.unity[a-z0-9.]*"` —— 只有 `unitychina.cn` 即国区，只有 `unity3d.com` 即国际版。
4. **国区配置的持久化污染**：`%APPDATA%\UnityHub\cloudConfig.json`（`portal: id.unity.cn`、`identity: api.unity.cn`、`license: license.unity.cn`）。删除后 Hub 会重新拉取，只要网络仍被地域重定向，就还会写回国区配置。
5. **官方本地覆盖不够用**：`C:\ProgramData\Unity\config\services-config.json`（GlobalMachineSettings）只能覆盖许可证相关项（licensingServiceBaseUrl 等），覆盖不了 portal/identity。
6. **拉取失败会回退内置默认**：Hub 的 CloudConfig 拉取 404/失败时，日志记 `Fallback to default data`，使用编译进 app.asar 的国际版默认配置。这就是补丁方案的原理。
7. **asar 补丁必须等长替换**：asar 内部用字节偏移定位文件，字符串变长 2 字节即全部错位损坏。用 Latin-1（codepage 28591）编码做字节↔字符无损转换后再 `.Replace()`。
8. **Program Files 写入需管理员权限**。NSIS 安装器（`UnityHubSetup.exe /S /allusers`）自带 manifest 会自提权弹 UAC；脚本直接写 `app.asar` 需 `-Verb RunAs`。
9. **Wayback Machine 存档可信**：`https://web.archive.org/web/<ts>id_/<url>`（`id_` 取原始字节）+ `Get-AuthenticodeSignature` 验证签发者为 `Unity Technologies SF`（美国总部）即可确认是官方原包。Wayback 存有 Hub 安装包的快照。
10. **国际版 Hub 的编辑器管理**：已装编辑器在 `<安装路径>\Hub\Editor\<version>\`，Hub 自动扫描发现，无需重装。
11. **Unity 6+ 完全不在国区体系**：国区 releases 列表（被 307 后拿到的）最高只有 2022.3.x；`download.unitychina.cn` 上 Unity 6 安装包 404；Wayback 也没存过编辑器安装包。装 Unity 6 必须用**日本/美国/新加坡出口**的代理（香港出口仍被重定向）。
12. **Unity Release API 不受地域重定向**：`https://services.api.unity.com/unity/editor/release/v1/releases?limit=6&order=RELEASE_DATE_DESC&stream=LTS&platform=WINDOWS&architecture=X86_64` 返回最新版本、changeset、官方直链和 downloadSize，大陆 IP 也能直连查询。
13. **Hub 配置文件格式（大坑）**：`%APPDATA%\UnityHub\` 下的 `secondaryInstallPath.json`、`secondaryDownloadLocation.json` 由 electron-json-storage 读取，**整个文件必须是一个合法 JSON 值**（裸 JSON 字符串，如 `"A:\\Unity\\Hub\\Editor"`）。用 shell printf/heredoc 写极容易被反斜杠转义折叠成非法 JSON（Hub 报 `Invalid data` 并把配置重置为空）。**一律用文件写入工具（Write/Edit）写这类配置**。
14. **编辑器发现机制**：Hub 扫描两个目录 —— 固定默认路径 `C:\Program Files\Unity\Hub\Editor` + `secondaryInstallPath` 指定的自定义路径，合并结果；`editors.json` 只存「手动定位」的编辑器，与扫描无关。迁移编辑器 = 移动文件夹 + 写对 secondaryInstallPath.json + 重启 Hub。
15. **shell 写 PowerShell 的转义坑**：Git Bash 双引号里 `$_` 会被吃掉；printf 的 `\\\\` 会被折叠。复杂逻辑写成 `.ps1` 文件执行；配置文件用 Write 工具写。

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

编辑器不受影响，`C:\Program Files\Unity\Hub\Editor\` 保留。

### 第三步：获取真正的国际版安装包

- 直连国际 CDN 会被 307 偷换（大陆/香港 IP）。可靠的替代源是 Wayback Machine 快照：
  ```
  https://web.archive.org/web/<时间戳>id_/https://public-cdn.cloud.unity3d.com/hub/prod/UnityHubSetup.exe
  ```
  快照查询：`https://archive.org/wayback/available?url=public-cdn.cloud.unity3d.com/hub/prod/UnityHubSetup.exe&timestamp=<yyyymmdd>`
- 安装前验证 Authenticode 签名（Status=Valid，Signer 含 Unity Technologies SF）。
- 静默安装：`UnityHubSetup.exe /S /allusers`。
- 装完立即用第一步的金标准 grep 验证构建内只有 `unity3d.com`。

### 第四步：清理国区配置缓存

关闭 Hub 进程后，把国区版留下的缓存移到备份目录（不要直接删，可回溯）：

```bash
mv "$APPDATA/UnityHub/cloudConfig.json" "$APPDATA/UnityHub/featureFlags.json" "$APPDATA/UnityHub/_cn_backup/"
```

### 第五步：判断是否需要补丁

启动 Hub 后看日志 `%APPDATA%\UnityHub\logs\info-log.json`：

- `Cloud Config endpoint: https://public-cdn.cloud.unity3d.com/config/production` 且拉取成功 → 不需要补丁。
- 拉取结果仍含 `unity.cn`（被 307 重定向了）→ 需要第六步补丁。

### 第六步：app.asar 等长补丁（强制回退国际版默认配置）

原理：把配置拉取 URL 改成必 404 的路径，触发 Hub 的 fallback-to-default 逻辑。**必须等长替换**：

```
旧: https://public-cdn.cloud.unity3d.com/config/
新: https://public-cdn.cloud.unity3d.com/confx4/     # 等长，43 字符
```

补丁脚本（需管理员运行，先备份 `app.asar.intl-backup`）：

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

以管理员运行：`Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','<脚本路径>'`

### 第七步：验证

1. 启动 Hub，日志确认：`Cloud Config endpoint: .../confx4/production` → `Fallback to default data`。
2. 日志中 `grep id.unity.cn / api.unity.cn / license.unity.cn` 应为零结果。
3. `%APPDATA%\UnityHub\cloudConfig.json` 不应存在（或内容为国际端点）。
4. 用户点「登录」，浏览器应打开 `id.unity.com`。

## 维护注意

- **Hub 自动升级会覆盖 app.asar**，升级后若又跳国区，重跑补丁脚本即可（脚本自带备份保护）。
- 版本没有 `-cN` 后缀不可信，永远以 `app.asar` 的域名 grep 为准。
- 用户若日后切到日/美/新代理节点，其实不需要补丁也能工作；补丁是给"只有香港节点/无代理"场景的，两者共存无冲突。

## 扩展任务 A：安装新编辑器到自定义盘（以 Unity 6 为例）

### 查最新版本（绕过国区列表）

用 Release API（不要用 Hub 的 releases 列表 —— 被地域重定向成国区列表，没有 Unity 6）：

```bash
curl -s "https://services.api.unity.com/unity/editor/release/v1/releases?limit=6&order=RELEASE_DATE_DESC&stream=LTS&platform=WINDOWS&architecture=X86_64"
```

取 `version` + `downloads[0].url`（官方直链 `download.unity3d.com/download_unity/<changeset>/...`）+ `downloadSize.value`。

### 下载与校验

直链对大陆/香港 IP 会 302 到 `download.unitychina.cn`（Unity 6 在那儿 404），**必须经日/美/新出口代理下载**。下载后双重校验：文件大小逐字节等于 `downloadSize.value` + `Get-AuthenticodeSignature` 状态 Valid。

### 安装

NSIS 静默安装，`/D` 指定目录（必须放最后、不加引号、不带尾反斜杠），目录结构要落在 Hub 布局上（`<盘>:\Unity\Hub\Editor\<版本>\Editor\Unity.exe`）：

```powershell
Start-Process 'UnitySetup64-6000.3.29f1.exe' -ArgumentList '/S','/D=A:\Unity\Hub\Editor\6000.3.29f1' -Wait
```

### 指定 Hub 安装/下载路径（大软件不装 C 盘）

用 Write 工具写这两个文件（内容为合法 JSON 裸字符串，注意 `\\` 转义）：

- `%APPDATA%\UnityHub\secondaryInstallPath.json` → `"A:\\Unity\\Hub\\Editor"`
- `%APPDATA%\UnityHub\secondaryDownloadLocation.json` → 同上

重启 Hub 后日志验证：`Installer:ReleaseFileIO read A:\...\modules.json` 出现且无 `customInstallLocation` 报错即成功。

## 扩展任务 B：迁移已有编辑器到其它盘

1. 关闭 Hub 进程。
2. `robocopy "<源>\Hub\Editor\<版本>" "<目标>\Hub\Editor\<版本>" /E /MOVE /R:2 /W:5`（robocopy 退出码 ≤7 都算成功，1 = 正常复制）。编辑器是自包含的，移动后无需重装/重激活。
3. 写对 `secondaryInstallPath.json`（见上文格式坑），重启 Hub。
4. 验证：日志出现 `read <目标盘>\...\modules.json`，Installs 页显示全部编辑器；源盘目录清空。
5. 注意：各编辑器的卸载注册表项仍指向旧 C 盘路径，属无害残留；真要卸载时手动删目录即可。

## 环境适配提示

- 在 Git Bash 里写 PowerShell 管道时 `$_` 会被转义破坏（变成 `unsetenv.DisplayName` 之类报错），复杂 PS 逻辑一律写成 `.ps1` 脚本文件再用 `powershell -File` 执行。
- 大文件（130MB+ 的 app.asar）字节级搜索在 PS 5.1 里用 Latin-1 整读整写最快；不要用 ASCII 编码读二进制（>127 字节会变 `?` 损坏文件）。
