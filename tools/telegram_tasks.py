#!/usr/bin/env python3
import argparse
import json
import runpy
import sqlite3
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing

from championship_runner import PROJECT, RUNTIME, TaskError, run_task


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
                db.execute("INSERT OR IGNORE INTO jobs (id, text) VALUES (?, ?)",
                           (message["message_id"], text))
            db.execute("INSERT OR REPLACE INTO settings VALUES ('offset', ?)",
                       (update["update_id"] + 1,))


def init_db(db):
    db.executescript("""
        CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value INTEGER NOT NULL);
        CREATE TABLE IF NOT EXISTS jobs (
            id INTEGER PRIMARY KEY,
            text TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'new',
            result TEXT
        );
    """)
    with db:
        db.execute("INSERT OR IGNORE INTO settings VALUES ('since', ?)", (int(time.time()),))
        db.execute(
            "UPDATE jobs SET status='result', result=? WHERE status='running'",
            ("Исполнитель перезапустился во время задачи. Проверь историю проекта перед повтором.",),
        )


def reply(api, chat_id, thread, task_id, text):
    budget = 3900
    encoded = text.encode("utf-16-le")
    if len(encoded) > budget * 2:
        text = encoded[:budget * 2 - 2].decode("utf-16-le", errors="ignore") + "…"
    api("sendMessage", {
        "chat_id": chat_id,
        "message_thread_id": thread,
        "reply_parameters": {"message_id": task_id, "allow_sending_without_reply": True},
        "link_preview_options": {"is_disabled": True},
        "text": text,
    })


def send_pending(db, api, chat_id, thread):
    pending = db.execute(
        "SELECT id, status, result FROM jobs WHERE status IN ('new', 'result') ORDER BY id LIMIT 8"
    ).fetchall()
    for task_id, status, result in pending:
        if status == "new":
            text = f"Принято, задача №{task_id} добавлена в очередь."
            next_status = "queued"
        else:
            text = result
            next_status = "sent"
        reply(api, chat_id, thread, task_id, text)
        with db:
            if next_status == "sent":
                db.execute("UPDATE jobs SET status='sent', text='', result=NULL WHERE id=?", (task_id,))
            else:
                db.execute("UPDATE jobs SET status='queued' WHERE id=?", (task_id,))


def serve(db, api, api_error, chat_id, thread):
    future = None
    current = None
    with ThreadPoolExecutor(max_workers=1) as pool:
        while True:
            if future is not None and future.done():
                try:
                    summary = future.result()
                    result = f"Задача №{current} завершена.\n\n{summary}"
                except TaskError as error:
                    result = f"Задача №{current} остановилась. {error}"
                except Exception as error:
                    print(f"Задача №{current}: {type(error).__name__}", file=sys.stderr, flush=True)
                    result = f"Задача №{current} остановилась из-за ошибки исполнителя."
                with db:
                    db.execute("UPDATE jobs SET status='result', result=? WHERE id=?", (result, current))
                future = None
            try:
                send_pending(db, api, chat_id, thread)
                if future is None:
                    job = db.execute("SELECT id, text FROM jobs WHERE status='queued' ORDER BY id LIMIT 1").fetchone()
                    if job:
                        current, text = job
                        with db:
                            db.execute("UPDATE jobs SET status='running' WHERE id=?", (current,))
                        future = pool.submit(run_task, current, text)
                offset = db.execute("SELECT value FROM settings WHERE key='offset'").fetchone()
                updates = api("getUpdates", {"offset": offset[0] if offset else 0,
                                             "timeout": 3, "allowed_updates": ["message"]})
                register_updates(db, updates, chat_id, thread)
            except api_error as error:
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
    print(f"Очередь Telegram активна в теме {thread}.", flush=True)
    with closing(sqlite3.connect(RUNTIME / "tasks.sqlite3")) as db:
        init_db(db)
        serve(db, api, methods["TelegramError"], chat_id, thread)


if __name__ == "__main__":
    main()
