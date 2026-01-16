import flet as ft
from src.models.room import Room
from src.features.auth.auth_controller import AuthController
from src.features.room.room_repository import list_rooms, create_room as api_create_room
from src.core.theme import show_snack


def RoomScreen(page: ft.Page):
    rooms_column = ft.Column(scroll=ft.ScrollMode.AUTO)

    def build_room_card_from_dict(room_dict):
        room_id = room_dict.get("id")
        return ft.Container(
            content=ft.Column([
                ft.Text(room_dict.get("name"), size=18, weight="bold"),
                ft.Text(f"Habits: {room_dict.get('habits_count', '?')}", size=14),
                ft.Row(
                    [
                        ft.ElevatedButton(
                            "Enter",
                            on_click=lambda _: page.go(f"/room/{room_id}") if room_id else None,
                        ),
                    ],
                    alignment=ft.MainAxisAlignment.END,
                ),
            ]),
            padding=10,
            bgcolor=ft.Colors.SURFACE_VARIANT,
            border_radius=10
        )

    def build_room_card(room):
        # room may be a model or a dict from API
        if isinstance(room, dict):
            return build_room_card_from_dict(room)
        return ft.Container(
            content=ft.Column([
                ft.Text(room.name, size=18, weight="bold"),
                ft.Text(f"Habits: {len(room.habits)}", size=14),
                ft.Row(
                    [
                        ft.ElevatedButton(
                            "Enter",
                            on_click=lambda _: page.go(f"/room/{room.id}"),
                        ),
                    ],
                    alignment=ft.MainAxisAlignment.END,
                ),
            ]),
            padding=10,
            bgcolor=ft.Colors.SURFACE_VARIANT,
            border_radius=10
        )

    def load_rooms():
        user = AuthController.get_current_user()
        if not user:
            return
        # Try server
        try:
            rooms = list_rooms()
            rooms_column.controls = [build_room_card(r) for r in rooms]
            page.update()
            return
        except Exception:
            pass

        # Fallback to local DB
        rooms = Room.select().where(Room.user == user)
        rooms_column.controls = [build_room_card(room) for room in rooms]
        page.update()

    def create_room(e):
        def close_dlg(e):
            dlg.open = False
            page.update()

        def save_room(e):
            if name_field.value:
                user = AuthController.get_current_user()
                if not user:
                    close_dlg(e)
                    return
                # Try server
                try:
                    api_create_room(name_field.value)
                    load_rooms()
                    show_snack(page, "Room created")
                except Exception:
                    try:
                        Room.create(user=user, name=name_field.value)
                        load_rooms()
                        show_snack(page, "Room created")
                    except Exception as ex:
                        show_snack(page, str(ex))
                close_dlg(e)

        name_field = ft.TextField(label="Room Name")
        dlg = ft.AlertDialog(
            title=ft.Text("New Room"),
            content=name_field,
            actions=[
                ft.TextButton("Cancel", on_click=close_dlg),
                ft.TextButton("Create", on_click=save_room),
            ],
        )
        page.dialog = dlg
        dlg.open = True
        page.update()

    load_rooms()
    return ft.Container(
        content=ft.Column(
            [
                ft.Row(
                    [
                        ft.Text("My Rooms", size=24, weight="bold", expand=True),
                        ft.TextButton("Back to Dashboard", on_click=lambda _: page.go("/dashboard")),
                    ],
                    alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                ),
                ft.ElevatedButton("Create New Room", on_click=create_room),
                ft.Container(height=10),
                rooms_column,
            ]
        ),
        padding=20,
        expand=True,
    )
