import flet as ft
from src.features.habits.habit_controller import HabitController
from src.features.habits import habit_repository
from src.features.room.room_repository import list_rooms
from src.models.habit import Habit
from src.models.room import Room
from src.core.theme import show_snack


def RoomDetailScreen(page: ft.Page, room_id: int):
    room_name = ft.Text("Room", size=22, weight="bold", expand=True)
    habits_column = ft.Column(spacing=8, scroll=ft.ScrollMode.AUTO)
    messages_column = ft.Column(spacing=6, scroll=ft.ScrollMode.AUTO, height=180)
    messages = []
    habit_picker = ft.Dropdown(label="Habit", width=200)
    chat_input = ft.TextField(label="Message", expand=True)

    def load_room():
        # Try server
        try:
            rooms = list_rooms()
            for r in rooms:
                if r.get("id") == room_id:
                    room_name.value = r.get("name", "Room")
                    break
        except Exception:
            pass

        # Local fallback
        try:
            local_room = Room.get_by_id(room_id)
            room_name.value = local_room.name
        except Exception:
            pass

    def load_habits():
        # Try server
        try:
            habits = habit_repository.list_habits()
            habits = [h for h in habits if h.get("room_id") == room_id]
            habits_column.controls = [_build_habit_card_dict(h) for h in habits]
            habit_picker.options = [ft.dropdown.Option(h.get("name")) for h in habits]
            page.update()
            return
        except Exception:
            pass

        # Local fallback
        try:
            local_room = Room.get_by_id(room_id)
            habits = Habit.select().where(Habit.room == local_room)
            habits_column.controls = [_build_habit_card(h) for h in habits]
            habit_picker.options = [ft.dropdown.Option(h.name) for h in habits]
        except Exception:
            habits_column.controls = []
            habit_picker.options = []
        page.update()

    def _build_habit_card_dict(habit):
        return ft.Container(
            content=ft.Column(
                [
                    ft.Text(habit.get("name", "Habit"), weight="bold"),
                    ft.Text(f"Streak: {habit.get('streak', 0)}"),
                    ft.Text(f"Personality: {habit.get('personality', 'disciplined')}"),
                ],
                spacing=2,
            ),
            padding=10,
            bgcolor=ft.Colors.SURFACE_VARIANT,
            border_radius=10,
        )

    def _build_habit_card(habit):
        return ft.Container(
            content=ft.Column(
                [
                    ft.Text(habit.name, weight="bold"),
                    ft.Text(f"Streak: {habit.streak}"),
                    ft.Text(f"Personality: {habit.personality}"),
                ],
                spacing=2,
            ),
            padding=10,
            bgcolor=ft.Colors.SURFACE_VARIANT,
            border_radius=10,
        )

    def create_habit(e):
        def close_dlg(_):
            dlg.open = False
            page.update()

        name_field = ft.TextField(label="Habit Name")

        def save(_):
            if not name_field.value:
                return
            # Try server with room id first
            try:
                habit_repository.create_habit(name_field.value, room_id=room_id)
                show_snack(page, "Habit created")
                close_dlg(None)
                load_habits()
                return
            except Exception:
                pass

            # Local fallback
            try:
                local_room = Room.get_by_id(room_id)
                ok, msg = HabitController.create_habit(name_field.value, room=local_room)
                show_snack(page, msg)
                close_dlg(None)
                load_habits()
            except Exception as ex:
                show_snack(page, str(ex))

        dlg = ft.AlertDialog(
            title=ft.Text("New Habit"),
            content=name_field,
            actions=[
                ft.TextButton("Cancel", on_click=close_dlg),
                ft.TextButton("Create", on_click=save),
            ],
        )
        page.dialog = dlg
        dlg.open = True
        page.update()

    def invite_members(e):
        def close_dlg(_):
            dlg.open = False
            page.update()

        user_field = ft.TextField(label="Invite by username or email")

        def send_invite(_):
            if user_field.value:
                show_snack(page, f"Invitation sent to {user_field.value}")
            close_dlg(None)

        dlg = ft.AlertDialog(
            title=ft.Text("Invite Friends"),
            content=user_field,
            actions=[
                ft.TextButton("Cancel", on_click=close_dlg),
                ft.TextButton("Send", on_click=send_invite),
            ],
        )
        page.dialog = dlg
        dlg.open = True
        page.update()

    def add_message(text, sender="You"):
        messages.append((sender, text))
        messages_column.controls = [
            ft.Container(
                content=ft.Text(f"{s}: {t}"),
                padding=6,
                bgcolor=ft.Colors.SURFACE,
                border_radius=6,
            )
            for s, t in messages[-20:]
        ]
        page.update()

    def send_message(e):
        if not chat_input.value:
            return
        target = habit_picker.value or "Habit"
        add_message(chat_input.value, sender=f"You -> {target}")
        chat_input.value = ""
        page.update()

    load_room()
    load_habits()

    return ft.Container(
        content=ft.Column(
            [
                ft.Row(
                    [
                        room_name,
                        ft.TextButton("Settings / Invite", on_click=invite_members),
                        ft.TextButton("Leave Room", on_click=lambda _: page.go("/room")),
                        ft.TextButton("Back to Dashboard", on_click=lambda _: page.go("/dashboard")),
                    ],
                    alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                ),
                ft.Row(
                    [
                        ft.ElevatedButton("Create Habit", on_click=create_habit),
                    ]
                ),
                ft.Text("Habits", size=16, weight="bold"),
                habits_column,
                ft.Container(height=10),
                ft.Text("Chat with your habits", size=16, weight="bold"),
                ft.Row([habit_picker, chat_input, ft.ElevatedButton("Send", on_click=send_message)]),
                messages_column,
            ],
            expand=True,
            spacing=10,
        ),
        padding=20,
        expand=True,
    )
