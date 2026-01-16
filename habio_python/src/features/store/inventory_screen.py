import flet as ft
from src.models.inventory import InventoryItem, ShopItem
from src.features.auth.auth_controller import AuthController
from src.features.store.store_repository import list_inventory
from src.core.theme import card_container, primary_button, section_title, show_snack
import os


def _maybe_image_control(path_or_emoji):
    if isinstance(path_or_emoji, str) and any(path_or_emoji.lower().endswith(ext) for ext in ('.png', '.jpg', '.jpeg', '.svg')):
        candidate = os.path.join('assets', 'images', path_or_emoji)
        try:
            return ft.Image(src=candidate, width=48, height=48)
        except Exception:
            return ft.Text(path_or_emoji, size=30)
    return ft.Text(path_or_emoji, size=30)


def InventoryScreen(page: ft.Page):
    items_column = ft.Column(scroll=ft.ScrollMode.AUTO)

    def load_inventory():
        user = AuthController.get_current_user()
        if not user:
            return

        # Try server
        try:
            items = list_inventory()
            items_column.controls = [build_item_card_dict(it) for it in items]
            page.update()
            return
        except Exception:
            pass

        # Try server
        try:
            items = list_inventory()
            items_column.controls = [build_item_card_dict(it) for it in items]
            page.update()
            return
        except Exception:
            pass

        items = (InventoryItem
                 .select(InventoryItem, ShopItem)
                 .join(ShopItem)
                 .where(InventoryItem.user == user))

        items_column.controls = [build_item_card(item) for item in items]
        page.update()

    def build_item_card_dict(it):
        return card_container(
            ft.Row(
                controls=[
                    _maybe_image_control(it.get('icon_path')),
                    ft.Column([
                        ft.Text(it.get('name'), weight="bold"),
                        ft.Text(f"Quantity: {it.get('quantity')}", size=12),
                        ft.Text(it.get('description', ''), size=12),
                    ], expand=True),
                    primary_button('Use', on_click=lambda e: show_snack(page, f"Used {it.get('name')}") , small=True)
                ]
            )
        )

    def build_item_card(inv_item):
        item = inv_item.item
        return ft.Container(
            content=ft.Row(
                controls=[
                    _maybe_image_control(item.icon_path),
                    _maybe_image_control(item.icon_path),
                    ft.Column([
                        ft.Text(item.name, weight="bold"),
                        ft.Text(f"Quantity: {inv_item.quantity}"),
                        ft.Text(item.description, size=12),
                    ], expand=True),
                ]
            ),
            padding=10,
            bgcolor=ft.Colors.SURFACE_VARIANT,
            border_radius=10
        )

    load_inventory()
    return ft.Container(
        content=ft.Column([
            ft.Row(
                [
                    section_title("My Inventory"),
                    ft.TextButton("Back to Dashboard", on_click=lambda _: page.go("/dashboard")),
                ],
                alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
            ),
            ft.Container(height=10),
            items_column
        ]),
        padding=20,
        expand=True
    )
