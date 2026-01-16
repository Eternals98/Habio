import base64
import flet as ft
import os
import threading

# 🎨 Improved Habio Theme - Cozy & Inviting
PRIMARY = ft.Colors.BLUE_600
PRIMARY_LIGHT = ft.Colors.BLUE_400
ACCENT = ft.Colors.CYAN_400
ACCENT_WARM = ft.Colors.ORANGE_400
BG = ft.Colors.BLUE_50
SURFACE = ft.Colors.WHITE
CARD_BG = "#FFFFFF"
TEXT_PRIMARY = ft.Colors.BLUE_900
TEXT_MUTED = ft.Colors.TEAL_700
SUCCESS = ft.Colors.GREEN_400
ERROR = ft.Colors.RED_400
WARNING = ft.Colors.ORANGE_300

_BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(__file__)))
LOTTIE_BG = "assets/lottie/cozy_loop.json"
LOTTIE_BG_PATH = os.path.join(_BASE_DIR, "assets", "lottie", "cozy_loop.json")

BUTTON_STYLE = {
    "width": 140,
    "height": 44,
}

BUTTON_STYLE_SMALL = {
    "width": 96,
    "height": 36,
}


def section_title(text: str):
    return ft.Text(text, size=24, weight="bold", color=TEXT_PRIMARY)


def section_subtitle(text: str):
    return ft.Text(text, size=12, color=TEXT_MUTED)


def card_container(content, padding=14, bgcolor=None):
    return ft.Container(
        content=content,
        padding=padding,
        bgcolor=bgcolor or CARD_BG,
        border_radius=12,
        shadow=ft.BoxShadow(
            spread_radius=0,
            blur_radius=4,
            color=ft.Colors.with_opacity(0.1, ft.Colors.BLACK),
            offset=ft.Offset(0, 2)
        )
    )


def primary_button(label: str, on_click=None, small: bool = False):
    style = BUTTON_STYLE_SMALL if small else BUTTON_STYLE
    return ft.ElevatedButton(
        label,
        on_click=on_click,
        style=ft.ButtonStyle(
            bgcolor={ft.ControlState.DEFAULT: PRIMARY},
            color={ft.ControlState.DEFAULT: SURFACE},
            shape=ft.RoundedRectangleBorder(radius=8),
        ),
        width=style.get("width"),
        height=style.get("height"),
    )


def show_snack(page: ft.Page, text: str, seconds: int = 2):
    snack = ft.SnackBar(
        ft.Text(text, color=SURFACE),
        bgcolor=PRIMARY,
        duration=int(seconds * 1000),
    )
    page.snack_bar = snack
    snack.open = True
    page.update()
    # Auto-close after delay
    try:
        t = threading.Timer(seconds, lambda: (setattr(snack, 'open', False), page.update()))
        t.daemon = True
        t.start()
    except Exception:
        pass


def press_effect(button: ft.ElevatedButton, page: ft.Page, temp_label: str="...", duration: float=0.14):
    if not button:
        return

    orig_disabled = button.disabled
    orig_content = button.content

    button.disabled = True
    button.content = ft.Text(temp_label)
    page.update()

    def _restore():
        button.disabled = orig_disabled
        button.content = orig_content
        try:
            page.update()
        except Exception:
            pass

    t = threading.Timer(duration, _restore)
    t.daemon = True
    t.start()


def _ignore_pointer(content):
    ignore_pointer = getattr(ft, "IgnorePointer", None)
    if ignore_pointer:
        return ignore_pointer(content=content)
    return content


def _has_lottie_asset(src: str) -> bool:
    if not src:
        return False
    if os.path.isabs(src):
        return os.path.exists(src)
    if src == LOTTIE_BG:
        return os.path.exists(LOTTIE_BG_PATH)
    return True


def image_fit_contain():
    return ft.ImageFit.CONTAIN if hasattr(ft, "ImageFit") else "contain"


def image_fit_cover():
    return ft.ImageFit.COVER if hasattr(ft, "ImageFit") else "cover"


def cozy_wrap(content, lottie_src: str = LOTTIE_BG, lottie_opacity: float = 0.2):
    background = ft.Container(
        expand=True,
        gradient=ft.LinearGradient(
            begin=ft.Alignment.TOP_LEFT,
            end=ft.Alignment.BOTTOM_RIGHT,
            colors=["#EAF3FF", "#F6FBFF", "#EEF2FF"],
        ),
    )

    layers = [background]
    lottie_cls = getattr(ft, "Lottie", None)
    if lottie_cls and _has_lottie_asset(lottie_src):
        lottie = lottie_cls(
            src=lottie_src,
            repeat=True,
            animate=True,
            fit=image_fit_cover(),
        )
        layers.append(_ignore_pointer(ft.Container(content=lottie, opacity=lottie_opacity, expand=True)))

    layers.append(ft.Container(content=content, expand=True))
    return ft.Stack(layers, expand=True)


def image_from_file(path: str, width: int = 0, height: int = 0, opacity: float = 1.0):
    if not path or not os.path.exists(path):
        return None
    try:
        with open(path, "rb") as f:
            data = base64.b64encode(f.read()).decode("ascii")
        return ft.Image(
            src_base64=data,
            width=width or None,
            height=height or None,
            fit=image_fit_contain(),
            opacity=opacity,
        )
    except Exception:
        return None

