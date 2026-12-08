"""Browser front panel for the real FlipperEmu QEMU machine."""
from __future__ import annotations

import asyncio
import json
import os
import pathlib
import tempfile
from contextlib import asynccontextmanager

from fastapi import FastAPI, File, HTTPException, UploadFile, WebSocket, WebSocketDisconnect
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

ROOT = pathlib.Path(__file__).resolve().parents[1]
DEVICE = os.environ.get("FLIPPEREMU_DEVICE", "browser")
DEVICE_DIR = ROOT / "devices" / DEVICE
PANEL = DEVICE_DIR / "panel.sock"
DEFAULT_FW = ROOT / "assets" / "firmware" / "momentum-mntm-012.zip"
KEYS = {"up", "down", "left", "right", "ok", "back"}
boot_lock = asyncio.Lock()
events: set[asyncio.Queue] = set()
state = {"booting": False, "running": False, "connected": False,
         "firmware": "Momentum mntm-012", "message": "Ожидает запуска"}
server_process: asyncio.subprocess.Process | None = None


async def emit(data: dict):
    state.update(data)
    for queue in tuple(events):
        try:
            queue.put_nowait(data)
        except asyncio.QueueFull:
            pass


async def run_cli(*args: str, timeout: int = 20) -> tuple[int, str]:
    proc = await asyncio.create_subprocess_exec(
        str(ROOT / "flipperemu"), "-d", DEVICE, *args,
        cwd=ROOT, stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.STDOUT)
    try:
        output, _ = await asyncio.wait_for(proc.communicate(), timeout)
    except asyncio.TimeoutError:
        proc.kill()
        await proc.wait()
        raise HTTPException(504, "Команда эмулятора не завершилась вовремя")
    return proc.returncode or 0, output.decode("utf-8", "replace")[-6000:]


async def ensure_qemu():
    global server_process
    binary = ROOT / "build" / "qemu" / "qemu-system-arm"
    if binary.is_file():
        return
    await emit({"booting": True, "message": "Собираю QEMU backend при первом запуске…"})
    proc = await asyncio.create_subprocess_exec(
        "bash", "scripts/setup_qemu.sh", cwd=ROOT,
        stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
    server_process = proc
    while True:
        line = await proc.stdout.readline()
        if not line:
            break
        await emit({"message": line.decode("utf-8", "replace").strip()[-300:]})
    code = await proc.wait()
    server_process = None
    if code:
        await emit({"booting": False, "message": "Сборка QEMU завершилась с ошибкой"})
        raise HTTPException(500, "Не удалось собрать QEMU backend. Проверьте Event Log.")


@asynccontextmanager
async def lifespan(_app: FastAPI):
    yield
    if state["running"]:
        try:
            await run_cli("stop", timeout=30)
        except Exception:
            pass


app = FastAPI(title="FlipperEmu Web", lifespan=lifespan)
app.mount("/static", StaticFiles(directory=ROOT / "web" / "static"), name="static")


@app.get("/")
async def home():
    return FileResponse(ROOT / "web" / "static" / "index.html")


@app.get("/api/status")
async def get_status():
    return state


@app.post("/api/boot")
async def boot(firmware: UploadFile | None = File(default=None)):
    async with boot_lock:
        await emit({"booting": True, "message": "Подготовка QEMU и прошивки…"})
        try:
            await ensure_qemu()
            firmware_path = DEFAULT_FW
            if firmware and firmware.filename:
                suffix = pathlib.Path(firmware.filename).suffix.lower()
                if suffix not in {".zip", ".tgz", ".dfu", ".bin", ".elf", ".hex"}:
                    raise HTTPException(400, "Поддерживаются ZIP/TGZ, DFU, BIN, ELF и HEX")
                if suffix == ".hex":
                    raise HTTPException(400, "HEX пока нужно предварительно преобразовать в BIN")
                data = await firmware.read()
                if len(data) > 256 * 1024 * 1024:
                    raise HTTPException(413, "Файл прошивки больше лимита 256 МБ")
                (ROOT / "devices").mkdir(parents=True, exist_ok=True)
                fd, temp_name = tempfile.mkstemp(prefix="flipper-fw-", suffix=suffix,
                                                  dir=ROOT / "devices")
                os.close(fd)
                firmware_path = pathlib.Path(temp_name)
                firmware_path.write_bytes(data)
            else:
                temp_name = None
            try:
                if state["running"]:
                    await run_cli("stop", timeout=30)
                    await asyncio.sleep(.8)
                await emit({"message": "Загружаю прошивку и запускаю виртуальный Flipper…"})
                code, output = await run_cli("run", "--headless", "--detach",
                                             "--audio", "none", "-f", str(firmware_path),
                                             timeout=900)
                if code:
                    raise HTTPException(500, output)
                state["running"] = True
                state["connected"] = False
                await emit({"booting": False, "running": True,
                            "message": "Прошивка запущена; подключаю LCD…"})
                for _ in range(50):
                    if PANEL.exists():
                        break
                    await asyncio.sleep(.2)
                return {"ok": True, "message": "Эмулятор запущен"}
            finally:
                if temp_name:
                    pathlib.Path(temp_name).unlink(missing_ok=True)
        except HTTPException as error:
            await emit({"booting": False, "message": str(error.detail)[:300]})
            raise
        except Exception as error:
            await emit({"booting": False, "message": str(error)[:300]})
            raise HTTPException(500, str(error)) from error


@app.post("/api/{action}")
async def command(action: str):
    commands = {"pause": "pause", "resume": "continue", "reset": "reset", "stop": "stop"}
    if action not in commands:
        raise HTTPException(404, "Неизвестная команда")
    if not state["running"] and action != "stop":
        raise HTTPException(409, "Сначала запустите прошивку")
    code, output = await run_cli(commands[action], timeout=30)
    if code:
        raise HTTPException(500, output)
    if action == "stop":
        await emit({"running": False, "connected": False, "message": "Эмулятор остановлен"})
    elif action == "pause":
        await emit({"message": "Пауза"})
    elif action == "resume":
        await emit({"message": "Выполнение прошивки"})
    elif action == "reset":
        await emit({"message": "Перезапуск устройства"})
    return {"ok": True}


@app.websocket("/ws/panel")
async def panel(websocket: WebSocket):
    await websocket.accept()
    queue: asyncio.Queue = asyncio.Queue(maxsize=3)
    events.add(queue)
    reader = writer = None
    try:
        await websocket.send_json({"type": "state", **state})
        while True:
            if reader is None:
                try:
                    reader, writer = await asyncio.wait_for(
                        asyncio.open_unix_connection(str(PANEL)), timeout=.5)
                    writer.write(b"hello FlipperEmu browser panel 1\n")
                    await writer.drain()
                    await emit({"connected": True, "message": "Связь с LCD установлена"})
                except (OSError, asyncio.TimeoutError):
                    try:
                        item = await asyncio.wait_for(queue.get(), .25)
                        await websocket.send_json({"type": "state", **item})
                    except asyncio.TimeoutError:
                        pass
                    continue
            read_task = asyncio.create_task(reader.readline())
            recv_task = asyncio.create_task(websocket.receive_json())
            done, pending = await asyncio.wait(
                {read_task, recv_task}, return_when=asyncio.FIRST_COMPLETED)
            for task in pending:
                task.cancel()
            for task in done:
                value = task.result()
                if task is read_task:
                    if not value:
                        writer.close()
                        await writer.wait_closed()
                        reader = writer = None
                        await emit({"connected": False, "message": "Ожидание QEMU panel-link"})
                        continue
                    parts = value.decode("ascii", "replace").strip().split(" ", 1)
                    if parts[0] == "lcd" and len(parts) == 2 and len(parts[1]) == 2048:
                        await websocket.send_json({"type": "lcd", "frame": parts[1]})
                    elif parts[0] == "running":
                        await websocket.send_json({"type": "cpu", "running": len(parts) < 2 or parts[1] == "1",
                                                   "reason": parts[2] if len(parts) > 2 else ""})
                    elif parts[0] in {"backlight", "led", "vibro", "speaker"}:
                        await websocket.send_json({"type": parts[0], "value": parts[1] if len(parts) > 1 else ""})
                    elif parts[0] == "hello":
                        await websocket.send_json({"type": "hello", "value": value.decode("ascii", "replace").strip()})
                elif isinstance(value, dict):
                    key = value.get("key")
                    action = value.get("action")
                    if key in KEYS and action in {"press", "release"}:
                        writer.write(f"{action} {key}\n".encode("ascii"))
                        await writer.drain()
    except (WebSocketDisconnect, OSError, RuntimeError):
        pass
    finally:
        events.discard(queue)
        if writer:
            writer.close()
            try:
                await writer.wait_closed()
            except OSError:
                pass
