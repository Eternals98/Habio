import asyncio
import os
import flet as ft
from src.features.auth.auth_controller import AuthController
from src.core.theme import image_from_file, image_fit_contain

_BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__))))
_WELCOME_GIF_SRC = "assets/lottie/Welcome.gif"
_WELCOME_GIF_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "Welcome.gif")
_BIRD_GIF_SRC = "assets/lottie/Wavey Birdie.gif"
_BIRD_GIF_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "Wavey Birdie.gif")
_WELCOME_SRC = "assets/lottie/Welcome.json"
_WELCOME_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "Welcome.json")
_BIRD_SRC = "assets/lottie/Wavey Birdie.json"
_BIRD_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "Wavey Birdie.json")


def WelcomeScreen(page: ft.Page, delay: float = 6.0):
    user = AuthController.get_current_user()
    if not user:
        page.go("/login")
        return ft.Container()

    done = {"value": False}

    lottie_cls = getattr(ft, "Lottie", None)

    def maybe_lottie(src, path, width=260, height=260, opacity=1.0):
        if not lottie_cls or not os.path.exists(path):
            return None
        return lottie_cls(
            src=src,
            repeat=True,
            animate=True,
            fit=image_fit_contain(),
            width=width,
            height=height,
            opacity=opacity,
        )

    def maybe_gif(src, path, width=260, height=260, opacity=1.0):
        img = image_from_file(path, width=width, height=height, opacity=opacity)
        if img:
            return img
        if not os.path.exists(path):
            return None
        return ft.Image(
            src=src,
            width=width,
            height=height,
            fit=image_fit_contain(),
            opacity=opacity,
        )

    welcome = maybe_gif(_WELCOME_GIF_SRC, _WELCOME_GIF_PATH, width=260, height=260, opacity=0.95) or \
        maybe_lottie(_WELCOME_SRC, _WELCOME_PATH, width=260, height=260, opacity=0.95)
    bird = maybe_gif(_BIRD_GIF_SRC, _BIRD_GIF_PATH, width=240, height=240, opacity=0.95) or \
        maybe_lottie(_BIRD_SRC, _BIRD_PATH, width=240, height=240, opacity=0.95)

    async def _go():
        await asyncio.sleep(delay)
        if done["value"] or page.route != "/welcome":
            return
        result = page.go("/dashboard")
        if asyncio.iscoroutine(result):
            await result

    try:
        page.run_task(_go)
    except Exception:
        pass

    def skip(_):
        done["value"] = True
        page.go("/dashboard")

    content = ft.Stack(
        [
            ft.Container(
                content=bird or ft.Text("Welcome!", size=26, weight="bold", color=ft.Colors.BLUE_GREY_900),
                alignment=ft.Alignment(0, -0.2),
                expand=True,
            ),
            ft.Container(
                content=welcome,
                alignment=ft.Alignment(0, 0.65),
                expand=True,
            ) if welcome else ft.Container(),
            ft.Container(
                content=ft.TextButton("Skip", on_click=skip),
                alignment=ft.Alignment(0.9, -0.9),
                expand=True,
            ),
        ],
        expand=True,
    )

    return content
