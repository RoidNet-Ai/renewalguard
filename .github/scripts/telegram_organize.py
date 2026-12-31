#!/usr/bin/env python3
"""Organize the APK Telegram group using the existing user session in CI secrets.

Modes:
  list            print APK messages, newest first, with duplicate/superseded
                  candidates (same app, older than the newest APK for it)
  delete IDS      delete comma-separated message ids (revoke for everyone)

Secrets come from env only (TELEGRAM_API_ID/HASH/SESSION/CHAT_ID) and are
never printed.
"""
import asyncio
import os
import re
import sys
from collections import defaultdict

from telethon import TelegramClient
from telethon.sessions import StringSession


def app_key(filename, caption, mid):
    m = re.search(r"🚀\s*([a-z0-9][a-z0-9._-]*)", caption or "", re.I)
    if m:
        return m.group(1).lower()
    name = (filename or "").lower()
    if name and not name.startswith(("app-release", "app-arm", "app-x86", "app_")):
        return re.sub(r"[-_ ]?v?\d+\.\d+.*$", "", name.replace(".apk", ""))
    return f"unknown-{mid}"


async def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "list"
    api_id = os.environ["TELEGRAM_API_ID"].strip()
    api_hash = os.environ["TELEGRAM_API_HASH"].strip()
    session = os.environ["TELEGRAM_SESSION"].strip()
    chat_id = os.environ["TELEGRAM_CHAT_ID"].strip()
    client = TelegramClient(StringSession(session), int(api_id), api_hash)
    await client.connect()
    try:
        if not await client.is_user_authorized():
            print("RESULT not_authorized")
            return 1
        target = None
        raw = chat_id
        try:
            target = await client.get_entity(int(raw) if raw.lstrip("-").isdigit() else raw)
        except Exception:
            async for d in client.iter_dialogs():
                if str(d.id) == raw or d.title == raw:
                    target = d.entity
                    break
        if target is None:
            print("RESULT chat_not_found")
            return 1
        print("CHAT", getattr(target, "title", ""), getattr(target, "id", ""))
        if mode == "delete":
            ids = [int(x) for x in sys.argv[2].split(",") if x.strip()]
            await client.delete_messages(target, ids, revoke=True)
            print("DELETED", ",".join(str(i) for i in ids))
            print("RESULT ok")
            return 0
        apks = []
        async for m in client.iter_messages(target, limit=5000):
            filename = None
            if m.document:
                for attr in m.document.attributes:
                    if getattr(attr, "file_name", None):
                        filename = attr.file_name
            caption = (m.message or "").replace("\n", " ")[:160]
            if filename and filename.lower().endswith(".apk"):
                apks.append((m.id, m.date, filename, caption))
        print("APK_COUNT", len(apks))
        groups = defaultdict(list)
        for mid, date, filename, caption in apks:
            groups[app_key(filename, caption, mid)].append((mid, date, filename, caption))
        candidates = []
        for app in sorted(groups):
            items = sorted(groups[app], key=lambda x: x[0], reverse=True)
            print(f"APP {app} count={len(items)} keep={items[0][0]}")
            for mid, date, filename, caption in items:
                tag = "KEEP" if mid == items[0][0] else "DELETE_CANDIDATE"
                if tag == "DELETE_CANDIDATE":
                    candidates.append(mid)
                print(tag, mid, date.isoformat() if date else "", filename, "|", caption)
        print("DELETE_CANDIDATES", ",".join(str(i) for i in sorted(candidates)))
        print("RESULT ok")
        return 0
    finally:
        await client.disconnect()


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
