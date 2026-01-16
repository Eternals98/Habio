import flet as ft
from src.features.auth.auth_controller import AuthController
from src.core.theme import show_snack


def CreditsScreen(page: ft.Page):
    user = AuthController.get_current_user()
    if not user:
        page.go("/login")
        return ft.Container()

    coins_text = ft.Text(f"Current HabiPoints: {user.coins}", weight="bold")
    custom_amount = ft.TextField(label="Custom amount", value="100")

    def add_credits(amount: int):
        if amount <= 0:
            show_snack(page, "Invalid amount")
            return
        user.coins += amount
        user.save()
        coins_text.value = f"Current HabiPoints: {user.coins}"
        show_snack(page, f"+{amount} HabiPoints added")
        page.update()

    def add_custom(e):
        try:
            amount = int(custom_amount.value or "0")
        except ValueError:
            amount = 0
        add_credits(amount)

    packages = ft.Row(
        [
            ft.ElevatedButton("100", on_click=lambda _: add_credits(100)),
            ft.ElevatedButton("500", on_click=lambda _: add_credits(500)),
            ft.ElevatedButton("1000", on_click=lambda _: add_credits(1000)),
        ],
        alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
    )

    return ft.Container(
        content=ft.Column(
            [
                ft.Row(
                    [
                        ft.Text("Buy HabiPoints", size=24, weight="bold", expand=True),
                        ft.TextButton("Back to Dashboard", on_click=lambda _: page.go("/dashboard")),
                    ],
                    alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                ),
                coins_text,
                ft.Text("Pick a pack", weight="bold"),
                packages,
                ft.Divider(),
                custom_amount,
                ft.ElevatedButton("Add custom amount", on_click=add_custom),
            ],
            spacing=10,
        ),
        padding=20,
        expand=True,
    )
