#!/usr/bin/env python3
import argparse
import json
import os
import re
import runpy
import sqlite3
import sys
import tempfile
import time
from contextlib import closing
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo


PROJECT = Path(__file__).resolve().parents[1]
RUNTIME = Path("/var/lib/game-championship-agent")
OMSK = ZoneInfo("Asia/Omsk")
PRIVATE_KEY = re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----")
TOKEN = re.compile(r"(?<![\w-])(?:\d{6,12}:|gh[pousr]_|github_pat_|sk-)[A-Za-z0-9_-]{20,}")
SECRET_VALUE = re.compile(
    r"(?im)(\b(?:[a-z][a-z0-9_]*_)?(?:token|secret|api[_-]?key|password|passwd)"
    r"\s*[:=]\s*['\"]?)[A-Za-z0-9+_/=.:@-]{8,}"
)


def redact(text):
    text = PRIVATE_KEY.sub("[секрет скрыт]", text)
    text = TOKEN.sub("[секрет скрыт]", text)
    return SECRET_VALUE.sub(r"\1[секрет скрыт]", text)


def register_updates(db, updates, chat_id, thread):
    since = int(db.execute("SELECT value FROM settings WHERE key='since'").fetchone()[0])
    with db:
        for update in sorted(updates, key=lambda row: row["update_id"]):
            message = update.get("message", {})
            text = message.get("text", "").strip()
            sender = message.get("from", {})
            if (
                message.get("date", 0) >= since
                and message.get("chat", {}).get("id") == chat_id
                and message.get("message_thread_id") == thread
                and sender
                and not sender.get("is_bot")
                and not message.get("sender_chat")
                and text
            ):
                db.execute("INSERT OR IGNORE INTO jobs (id, text, created_at) VALUES (?, ?, ?)",
                           (message["message_id"], redact(text), message["date"]))
            db.execute("INSERT OR REPLACE INTO settings VALUES ('offset', ?)",
                       (update["update_id"] + 1,))


def init_db(db):
    db.executescript("""
        CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value INTEGER NOT NULL);
        CREATE TABLE IF NOT EXISTS jobs (
            id INTEGER PRIMARY KEY,
            text TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'new',
            result TEXT,
            created_at INTEGER NOT NULL DEFAULT 0
        );
    """)
    with db:
        if "created_at" not in {row[1] for row in db.execute("PRAGMA table_info(jobs)")}:
            db.execute("ALTER TABLE jobs ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0")
        db.execute("INSERT OR IGNORE INTO settings VALUES ('since', ?)", (int(time.time()),))
        db.execute(
            "UPDATE jobs SET status='new', result=NULL WHERE status IN ('queued', 'running') AND text<>''"
        )


def save_request(task_id, text, created_at, thread):
    relative = Path("docs/tasks") / f"telegram-{task_id}.md"
    path = PROJECT / relative
    if path.resolve() != path:
        raise OSError("Путь к заявкам должен находиться в рабочем проекте.")
    if path.exists():
        if not path.is_file():
            raise OSError("Путь заявки занят.")
        return relative.as_posix()

    path.parent.mkdir(parents=True, exist_ok=True)
    date = datetime.fromtimestamp(created_at or time.time(), OMSK).strftime("%Y-%m-%d %H:%M")
    note = (
        f"# Заявка №{task_id}\n\n"
        f"- Статус — новая\n"
        f"- Создана — {date} (Омск)\n"
        f"- Источник — Telegram, тема №{thread}\n\n"
        f"## Задание\n\n{redact(text).strip()}\n"
    )
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=PROJECT / ".git",
                                     prefix="telegram-request-", delete=False) as handle:
        staged = Path(handle.name)
        try:
            handle.write(note)
            handle.flush()
            os.fsync(handle.fileno())
            try:
                os.link(staged, path)
            except FileExistsError:
                if path.is_symlink() or not path.is_file():
                    raise
        finally:
            staged.unlink(missing_ok=True)
    return relative.as_posix()


def save_pending(db, api, chat_id, thread):
    pending = db.execute(
        "SELECT id, text, created_at FROM jobs WHERE status='new' ORDER BY id LIMIT 8"
    ).fetchall()
    for task_id, text, created_at in pending:
        path = save_request(task_id, text, created_at, thread)
        api("sendMessage", {
            "chat_id": chat_id,
            "message_thread_id": thread,
            "reply_parameters": {"message_id": task_id, "allow_sending_without_reply": True},
            "text": f"Принято, заявка №{task_id} создана.\n{path}",
        })
        with db:
            db.execute("UPDATE jobs SET status='sent', text='', result=NULL WHERE id=?", (task_id,))


def serve(db, api, api_error, chat_id, thread):
    while True:
        try:
            save_pending(db, api, chat_id, thread)
            offset = db.execute("SELECT value FROM settings WHERE key='offset'").fetchone()
            updates = api("getUpdates", {"offset": offset[0] if offset else 0,
                                         "timeout": 3, "allowed_updates": ["message"]})
            register_updates(db, updates, chat_id, thread)
        except (api_error, OSError) as error:
            print(error, file=sys.stderr, flush=True)
            time.sleep(5)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--topic", required=True, type=int)
    thread = parser.parse_args().topic
    methods = runpy.run_path(str(PROJECT / "tools/sync-telegram.py"))
    token = methods["TOKEN_FILE"].read_text(encoding="utf-8").strip()
    chat_id = json.loads(methods["CONFIG"].read_text(encoding="utf-8"))["chat_id"]

    def api(method, payload):
        return methods["telegram"](token, method, payload)

    chat = api("getChat", {"chat_id": chat_id})
    bot = api("getMe", {})
    member = api("getChatMember", {"chat_id": chat_id, "user_id": bot["id"]})
    if not chat.get("is_forum") or chat.get("username") or member["status"] != "administrator":
        raise SystemExit("Для очереди нужна частная группа с темами и бот-администратор.")
    if api("getWebhookInfo", {})["url"]:
        raise SystemExit("У бота уже настроен webhook. Второй получатель не запущен.")
    print(f"Приём заявок Telegram активен в теме {thread}.", flush=True)
    with closing(sqlite3.connect(RUNTIME / "tasks.sqlite3")) as db:
        init_db(db)
        serve(db, api, methods["TelegramError"], chat_id, thread)


if __name__ == "__main__":
    main()
