import flet as ft
import asyncio
import os
from src.core.theme import image_from_file, image_fit_contain

_BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__))))
_GIF_SRC = "assets/lottie/Paw loading.gif"
_GIF_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "Paw loading.gif")
_LOTTIE_SRC = "assets/lottie/Paw loading.json"
_LOTTIE_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "Paw loading.json")


def LoadingScreen(page: ft.Page, delay: float = 1.2):
    started = {"value": False}

    async def _delayed_go():
        try:
            await asyncio.sleep(delay)
            result = page.go("/login")
            if asyncio.iscoroutine(result):
                await result
        except Exception:
            pass

    def start_timer():
        if started["value"]:
            return
        started["value"] = True
        try:
            page.run_task(_delayed_go)
        except Exception:
            pass

    gif = image_from_file(_GIF_PATH, width=220, height=220, opacity=1.0)

    lottie_cls = getattr(ft, "Lottie", None)
    lottie = None
    if not gif and lottie_cls and os.path.exists(_LOTTIE_PATH):
        lottie = lottie_cls(
            src=_LOTTIE_SRC,
            repeat=True,
            animate=True,
            fit=image_fit_contain(),
        )

    content = ft.Column(
        [
            ft.Container(height=8),
            gif or lottie or ft.ProgressRing(),
        ],
        alignment=ft.MainAxisAlignment.CENTER,
        horizontal_alignment=ft.CrossAxisAlignment.CENTER,
        expand=True,
    )

    start_timer()
    return content
