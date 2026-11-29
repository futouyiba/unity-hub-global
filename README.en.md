# Unity Hub Global Edition Skill

A Claude Code skill for replacing the China-edition Unity Hub with the **genuine international edition** on networks in mainland China / Hong Kong, and fixing the login redirect to `id.unity.cn`.

中文文档：[README.md](README.md)

## Why This Skill Exists

Unity operates a separate China edition (unity.cn / unitychina.cn) for mainland China and Hong Kong, whose accounts, licenses, and CDN are **completely disconnected** from the international system (unity.com / unity3d.com).

### The Deadlock: Phone Number Binding

- In the China system, accounts are typically logged in / bound with a **phone number**. Once a phone number has been used to log into an email-based account, they are deeply linked.
- After that account gets **blocked**, registering with a **new email address does not help** — the phone-to-account binding remains, and new accounts get implicated as well.
- The only way out is to move to the international system: install the international Unity Hub and sign in with an **email account on id.unity.com**.

### A Real-World Case (experienced by the author)

> We previously purchased the Unity (China edition) team subscription and topped up some funds. After we stopped using the service, they **kept charging us additional team subscription fees**. Because we didn't pay, **every member of our team had their account blocked** and could no longer sign in. Even after we explained that we hadn't used Unity's services for months and asked to leave, there was no way out — **pay, or you can't use it**.

Team subscriptions are bound to the China account system at the team level, so once a dispute arises, the blocking is team-wide and affects every member. That is why migrating to the international system as a whole is the only way out.

## Three Technical Hurdles (all solved)

| Problem | Cause | Solution |
|---|---|---|
| Installer swap | Akamai CDN 307-redirects the international installer to the China build for mainland-China and Hong Kong IPs (happens even without the `-cN` version suffix) | Fetch original bytes from the Wayback Machine + verify the Authenticode signature |
| Config pollution | China-edition cache `%APPDATA%\UnityHub\cloudConfig.json` points to `id.unity.cn` and gets rewritten after deletion | Move the cached config to a backup folder |
| Login redirect | Even the genuine international Hub fetches its online config through the geo-redirect and receives China-edition endpoints | **Equal-length patch** of `app.asar` so the config fetch 404s, triggering the Hub's built-in international fallback |

⚠️ **Critical gotcha**: asar archives locate files by byte offset, so the replacement string must be exactly the same length (2 extra bytes corrupt the whole archive). The patch uses Latin-1 (codepage 28591) for lossless byte↔char conversion.

## Usage

### Install as a Claude Code Skill

Clone this repository into your skills directory:

```bash
git clone https://github.com/futouyiba/unity-hub-global.git ~/.claude/skills/unity-hub-global
```

Afterwards, whenever a conversation mentions "Unity Hub redirects to id.unity.cn", "Unity account blocked / new email doesn't help", etc., Claude will automatically follow the full procedure in [SKILL.md](SKILL.md).

### Manual Steps

The complete 7-step procedure (identify the China build → uninstall → download international edition from Wayback → clear cached config → decide whether the patch is needed → apply the patch → verify) is documented in [SKILL.md](SKILL.md).

Patch script: a Hub update overwrites `app.asar`; if the redirect comes back after an update, run [apply-patch.ps1](apply-patch.ps1) as administrator.

## Rollback

The original file is backed up automatically as `C:\Program Files\Unity Hub\resources\app.asar.intl-backup` before patching; copy it back to restore the stock state.

## Disclaimer

This skill is only for migrating, on machines you own, to an account system you are entitled to use. It changes the config-fetch URL of the Hub installed on your own machine and involves no license cracking — the international Hub still requires a normal sign-in and license activation (the Personal tier is free).
