import flet as ft
import math
import random
import asyncio
from src.features.wheel.wheel_repository import list_prizes, spin
from src.features.auth.auth_controller import AuthController
from src.core.theme import section_title, card_container, primary_button, show_snack, press_effect
import os
from src.core.theme import image_from_file, image_fit_contain

_BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__))))
_WHEEL_SRC = "assets/images/wheel.png"
_WHEEL_PATH = os.path.join(_BASE_DIR, "assets", "images", "wheel.png")
_WHEEL_ALT_SRC = "assets/images/room_icons/wheel.png"
_WHEEL_ALT_PATH = os.path.join(_BASE_DIR, "assets", "images", "room_icons", "wheel.png")


def WheelScreen(page: ft.Page):
    prizes_col = ft.Column(scroll=ft.ScrollMode.AUTO)
    result_text = ft.Text("")
    spin_button = primary_button("Spin")
    spins_left = {"value": 3}
    spins_text = ft.Text(f"Spins: {spins_left['value']}", weight="bold", color=ft.Colors.TEAL_700)
    is_spinning = {"value": False}
    wheel_size = 320
    wheel_rotation = {"value": 0.0}
    wheel_image = image_from_file(_WHEEL_PATH, width=wheel_size, height=wheel_size, opacity=1.0)
    if not wheel_image:
        wheel_image = image_from_file(_WHEEL_ALT_PATH, width=wheel_size, height=wheel_size, opacity=1.0)
    if not wheel_image and os.path.exists(_WHEEL_PATH):
        wheel_image = ft.Image(src=_WHEEL_SRC, width=wheel_size, height=wheel_size, fit=image_fit_contain())
    if not wheel_image and os.path.exists(_WHEEL_ALT_PATH):
        wheel_image = ft.Image(src=_WHEEL_ALT_SRC, width=wheel_size, height=wheel_size, fit=image_fit_contain())
    wheel_container = ft.Container(
        content=wheel_image or ft.Text("Wheel image not found", color=ft.Colors.TEAL_600),
        width=wheel_size,
        height=wheel_size,
        alignment=ft.Alignment.CENTER,
        rotate=ft.Rotate(angle=wheel_rotation["value"]),
        bgcolor=ft.Colors.WHITE,
    )

    def _maybe_icon(path):
        if isinstance(path, str) and any(path.lower().endswith(ext) for ext in (".png", ".jpg", ".jpeg", ".svg")):
            candidate = os.path.join("assets", "images", path)
            try:
                return ft.Image(src=candidate, width=36, height=36)
            except Exception:
                return ft.Icon("star")
        return ft.Icon("star")

    def _render_wheel(rotation):
        wheel_container.rotate = ft.Rotate(angle=rotation)
        page.update()

    def load_prizes():
        try:
            prizes = list_prizes()
            controls = []
            for p in prizes:
                icon = _maybe_icon(p.get("icon_path"))
                controls.append(
                    ft.Container(
                        content=ft.Row(
                            [
                                icon,
                                ft.Column(
                                    [
                                        ft.Text(p.get("name")),
                                        ft.Text(f"({p.get('prize_type')})", size=10),
                                    ]
                                ),
                            ],
                            alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                        ),
                        padding=10,
                        bgcolor="#FFFFFF",
                        border_radius=12,
                        border=ft.Border.all(1, ft.Colors.BLUE_50),
                    )
                )

            prizes_col.controls = controls
            _render_wheel(wheel_rotation["value"])
            page.update()
            return
        except Exception:
            prizes_col.controls = [ft.Text("Unable to load prizes")]
            page.update()

    def show_result(result):
        show_snack(page, result.get('message') if isinstance(result, dict) else str(result))

    def do_spin(e):
        if spins_left["value"] <= 0:
            show_snack(page, "No spins left today")
            return
        if is_spinning["value"]:
            return
        # Press feedback
        press_effect(spin_button, page, temp_label="...", duration=2.2)

        pool = []
        try:
            pool = list_prizes()
            names = [p['name'] for p in pool] if pool else ["5 coins","10 coins","25 coins","50 coins"]
        except Exception:
            names = ["5 coins","10 coins","25 coins","50 coins"]

        # Call spin endpoint first (server applies prize), then animate a slow deceleration that lands on the prize
        try:
            res = spin()
        except Exception as ex:
            show_result(str(ex))
            return

        # determine target index
        prize_name = None
        if isinstance(res, dict):
            prize = res.get('prize') or {}
            prize_name = prize.get('name') or res.get('message')
        if not prize_name:
            prize_name = ""

        try:
            target_idx = names.index(prize_name)
        except ValueError:
            # prize not in the visible list; pick a random target for animation
            target_idx = random.randrange(len(names))

        async def animate_spin():
            is_spinning["value"] = True
            try:
                total_steps = random.randint(50, 90)
                step_angle = (2 * math.pi) / max(1, len(names))
                pointer_angle = -math.pi / 2
                spins = random.randint(4, 6)
                target_rotation = (spins * 2 * math.pi) + (pointer_angle - ((target_idx + 0.5) * step_angle))
                start_rotation = wheel_rotation["value"]

                for step_idx in range(1, total_steps + 1):
                    progress = step_idx / total_steps
                    # quadratic easing for smooth slow-down
                    delay = 0.02 + (0.4 * (progress ** 2))
                    eased = 1 - (1 - progress) * (1 - progress)
                    current_rot = start_rotation + ((target_rotation - start_rotation) * eased)
                    wheel_rotation["value"] = current_rot
                    _render_wheel(current_rot)
                    await asyncio.sleep(delay)

                spins_left["value"] -= 1
                spins_text.value = f"Spins: {spins_left['value']}"
                show_result(res)
            finally:
                is_spinning["value"] = False

        try:
            page.run_task(animate_spin)
        except Exception:
            # fallback to direct run if run_task unavailable
            asyncio.run(animate_spin())

    spin_button.on_click = do_spin

    load_prizes()
    wheel_view = ft.Container(
        content=ft.Stack(
            [
                ft.Container(content=wheel_container, alignment=ft.Alignment.CENTER, expand=True),
                ft.Container(
                    content=ft.Icon("arrow_drop_down", size=32, color=ft.Colors.BLUE_700),
                    alignment=ft.Alignment(0, -1),
                    expand=True,
                ),
            ],
            width=wheel_size,
            height=wheel_size,
        ),
        padding=12,
        bgcolor=ft.Colors.WHITE,
        border_radius=12,
        border=ft.Border.all(1, ft.Colors.BLUE_50),
    )

    return ft.Container(
        content=ft.Column(
            [
                ft.Row(
                    [
                        section_title('Wheel'),
                        spins_text,
                        ft.TextButton("Back to Dashboard", on_click=lambda _: page.go("/dashboard")),
                    ],
                    alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                ),
                ft.Container(content=wheel_view, height=wheel_size + 24),
                ft.Container(height=10),
                ft.Row([spin_button], alignment=ft.MainAxisAlignment.CENTER),
                ft.Container(height=10),
                ft.Text("Prizes", size=14, weight="bold", color=ft.Colors.TEAL_700),
                ft.Container(
                    content=prizes_col,
                    padding=12,
                    bgcolor="#FFFFFF",
                    border_radius=12,
                    border=ft.Border.all(1, ft.Colors.BLUE_50),
                ),
            ],
            expand=True,
        ),
        padding=20,
        expand=True,
    )
