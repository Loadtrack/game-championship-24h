#!/usr/bin/env python3
import fcntl
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
CONFIG = Path("/root/.config/game-championship-24h/telegram.json")
TOKEN_FILE = CONFIG.with_name("telegram.token")
STATE = ROOT / ".git/telegram-sync.json"
REPOSITORY = "https://github.com/Loadtrack/game-championship-24h"
MESSAGE_LIMIT = 4000


class TelegramError(Exception):
    pass


def telegram(token: str, method: str, payload: dict):
    request = Request(
        f"https://api.telegram.org/bot{token}/{method}",
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"},
    )
    try:
        try:
            response = urlopen(request, timeout=10)
        except HTTPError as error:
            response = error
        with response:
            result = json.load(response)
    except (OSError, ValueError):
        raise TelegramError(f"{method}: нет ответа от Telegram API") from None
    if not result.get("ok"):
        detail = str(result.get("description", "неизвестная ошибка")).replace(token, "[скрыто]")
        raise TelegramError(f"{method}: {detail}")
    return result["result"]


def message(source: str) -> str:
    if source == "git":
        history = subprocess.check_output(
            ["git", "-C", str(ROOT), "log", "main", "-8", "--format=%h  %s"],
            text=True,
        )
        body = "История Git\n\n" + history.strip()
        link = REPOSITORY + "/commits/main/"
    else:
        path = (ROOT / source).resolve()
        if not path.is_relative_to(ROOT / "docs") or path.suffix != ".md":
            raise ValueError(f"Источник должен быть Markdown-файлом в docs/: {source}")
        lines = []
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.startswith("|") and line.endswith("|"):
                field, _, value = line.strip("|").partition("|")
                if field.strip() == "Поле" and value.strip() == "Решение":
                    continue
                if value.strip() and not re.fullmatch(r"[ :\-]+", value):
                    lines.append(f"{field.strip()} — {value.strip()}")
            else:
                lines.append(re.sub(r"^#{1,6} ", "", line))
        body = "\n".join(lines).strip()
        link = REPOSITORY + "/blob/main/" + quote(path.relative_to(ROOT).as_posix())

    suffix = f"\n\nПолная версия\n{link}"
    limit = 2 * (MESSAGE_LIMIT - len(suffix))
    encoded = body.encode("utf-16-le")
    if len(encoded) > limit:
        body = encoded[:limit - 2].decode("utf-16-le", errors="ignore").rstrip() + "…"
    return body + suffix


def publish(token: str, chat_id: int, thread: int | None, text: str, previous: dict) -> int:
    payload = {
        "chat_id": chat_id,
        "text": text,
        "link_preview_options": {"is_disabled": True},
    }
    if previous:
        message_id = previous["message_id"]
        try:
            telegram(token, "editMessageText", dict(payload, message_id=message_id))
            return message_id
        except TelegramError as error:
            if "message is not modified" in str(error).lower():
                return message_id
            if "message to edit not found" not in str(error).lower():
                raise

    if thread is not None:
        payload["message_thread_id"] = thread
    sent = telegram(token, "sendMessage", dict(payload, disable_notification=True))
    return sent["message_id"]


def sync() -> int:
    settings = json.loads(CONFIG.read_text(encoding="utf-8"))
    token = TOKEN_FILE.read_text(encoding="utf-8").strip()
    if not re.fullmatch(r"[0-9]+:[A-Za-z0-9_-]+", token):
        raise ValueError("Укажи действующий токен бота в локальной конфигурации.")
    chat_id = settings["chat_id"]
    if type(chat_id) is not int or chat_id >= 0:
        raise ValueError("chat_id должен быть отрицательным числом.")
    topics = settings["topics"]
    if not isinstance(topics, dict) or not topics:
        raise ValueError("В topics нужна хотя бы одна тема.")
    if any(thread is not None and (type(thread) is not int or thread < 1) for thread in topics.values()):
        raise ValueError("Используй ID темы либо null для темы «Общее».")

    state = json.loads(STATE.read_text(encoding="utf-8")) if STATE.is_file() else {}
    checked_chat = False
    failed = False
    for source, thread in topics.items():
        if thread == 1:
            thread = None
        try:
            text = message(source)
            digest = hashlib.sha256(text.encode()).hexdigest()
            destination = [token.split(":", 1)[0], chat_id, thread]
            previous = state.get(source, {})
            if previous.get("destination") != destination:
                previous = {}
            if previous.get("digest") == digest:
                continue
            if not checked_chat:
                chat = telegram(token, "getChat", {"chat_id": chat_id})
                if chat.get("type") != "supergroup" or not chat.get("is_forum"):
                    raise ValueError("В указанном чате должны быть включены темы.")
                checked_chat = True
            message_id = publish(token, chat_id, thread, text, previous)
            state[source] = {"destination": destination, "digest": digest, "message_id": message_id}
            temp = STATE.with_suffix(".tmp")
            temp.write_text(json.dumps(state), encoding="utf-8")
            temp.replace(STATE)
            print(f"Обновлено сообщение для {source}.")
        except (OSError, ValueError, TelegramError, subprocess.CalledProcessError) as error:
            print(f"{source}: {error}", file=sys.stderr)
            failed = True
    return int(failed)


if __name__ == "__main__":
    try:
        with STATE.with_suffix(".lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            sys.exit(sync())
    except BlockingIOError:
        pass
    except (OSError, KeyError, TypeError, ValueError) as error:
        sys.exit(f"Проверь локальную конфигурацию Telegram: {error}")
