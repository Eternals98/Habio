import flet as ft
from src.features.auth.auth_controller import AuthController
from src.core.theme import show_snack


def ProfileScreen(page: ft.Page):
    user = AuthController.get_current_user()
    if not user:
        page.go("/login")
        return ft.Container()

    username_field = ft.TextField(label="Username", value=user.username or "")
    email_field = ft.TextField(label="Email", value=user.email or "")
    pet_name_field = ft.TextField(label="Pet name", value=user.pet_name or "")
    pet_type_field = ft.TextField(label="Pet type", value=user.pet_type or "")

    stats = ft.Column(
        [
            ft.Text(f"Level: {user.level}"),
            ft.Text(f"XP: {user.xp}"),
            ft.Text(f"HabiPoints: {user.coins}"),
        ],
        spacing=4,
    )

    def save_profile(e):
        user.username = username_field.value.strip()
        user.email = email_field.value.strip()
        user.pet_name = pet_name_field.value.strip()
        user.pet_type = pet_type_field.value.strip()
        try:
            user.save()
            show_snack(page, "Profile updated")
        except Exception as ex:
            show_snack(page, str(ex))

    return ft.Container(
        content=ft.Column(
            [
                ft.Row(
                    [
                        ft.Text("Profile", size=24, weight="bold", expand=True),
                        ft.TextButton("Back to Dashboard", on_click=lambda _: page.go("/dashboard")),
                    ],
                    alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                ),
                stats,
                ft.Divider(),
                username_field,
                email_field,
                pet_name_field,
                pet_type_field,
                ft.Container(height=10),
                ft.ElevatedButton("Save changes", on_click=save_profile),
                ft.TextButton("Buy HabiPoints", on_click=lambda _: page.go("/credits")),
            ],
            spacing=10,
        ),
        padding=20,
        expand=True,
    )
