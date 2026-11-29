# Unity Hub 国际版替换 Skill

一个 Claude Code 技能（Skill）：在中国大陆/香港网络环境下，把中国版 Unity Hub 换成**真正的国际版**，并修复登录仍跳转 `id.unity.cn` 的问题。

English documentation: [README.en.md](README.en.md)

## 为什么需要这个 Skill

Unity 在中国大陆/香港运营独立的国区体系（`unity.cn` / `unitychina.cn`），与国际体系（`unity.com` / `unity3d.com`）的账号、许可证、CDN **完全不互通**。

### 死结：手机号绑定

- 国区体系里常用**手机号**登录/绑定账号。手机号登录过某个邮箱账号后就深度绑定。
- 账号被 block 后，**换新邮箱注册也绕不开** —— 手机号与旧账号的绑定关系还在，新账号照样被牵连。
- 唯一出路：切换到国际体系 —— 装国际版 Unity Hub，用 **id.unity.com 上的邮箱账号**登录。

### 真实案例（作者亲身经历）

> 我们此前申请了 Unity（国区）团队版并充值了费用。停止使用其服务后，对方**仍然继续额外收取团队订阅费用**；未付费时，**团队里所有人的账号都被封掉**，全部无法登录。哪怕明确说明已几个月没有使用过 Unity 的服务、要求撤出，也没有退出途径 —— **不给钱就不让用**。

团队版订阅以团队为单位绑定在国区账号体系上，一旦产生纠纷，封禁是团队级的、波及所有成员。这就是必须整体迁移到国际体系的原因。

## 三道技术坎（均已解决）

| 问题 | 原因 | 解法 |
|---|---|---|
| 下载被偷换 | Akamai CDN 对大陆+香港 IP 把国际版安装包 307 重定向为国区构建（无 `-cN` 后缀也会发生） | 从 Wayback Machine 取原始字节 + 验证 Authenticode 签名 |
| 配置被污染 | 国区版缓存 `%APPDATA%\UnityHub\cloudConfig.json` 指向 `id.unity.cn`，删了还会被写回 | 备份移除缓存 |
| 登录被重定向 | 真国际版启动时拉在线配置，照样被 307 拿到国区配置 | **等长补丁** `app.asar`，让配置拉取 404，触发 Hub 内置国际版 fallback |

⚠️ **关键坑**：asar 内部靠字节偏移定位文件，替换字符串必须严格等长（差 2 字节全盘损坏）。补丁用 Latin-1（codepage 28591）做无损字节↔字符转换。

## 使用方法

### 作为 Claude Code Skill 安装

把本仓库放入技能目录：

```bash
git clone https://github.com/futouyiba/unity-hub-global.git ~/.claude/skills/unity-hub-global
```

之后在对话中提到「Unity Hub 跳国区」「id.unity.cn」「Unity 账号被 block / 换邮箱也没用」等，Claude 会自动按 [SKILL.md](SKILL.md) 的完整流程操作。

### 手动操作

完整 7 步流程（识别国区构建 → 卸载 → Wayback 下载国际版 → 清缓存 → 判断是否需补丁 → 打补丁 → 验证）见 [SKILL.md](SKILL.md)。

补丁脚本：Hub 升级会覆盖 `app.asar`，升级后若又跳国区，以管理员运行 [apply-patch.ps1](apply-patch.ps1) 即可。

## 回滚

补丁前会自动备份原始文件为 `C:\Program Files\Unity Hub\resources\app.asar.intl-backup`，复制回去即恢复原状。

## 免责声明

本 skill 仅用于在自己拥有的机器上迁移到自己有权使用的账号体系。修改的是本机安装的 Hub 的配置拉取地址，不涉及破解许可证 —— 国际版 Hub 仍需正常登录并激活许可证（Personal 版免费）。
