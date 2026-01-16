import flet as ft
import os
import sys
sys.path.append(os.path.dirname(os.path.dirname(__file__)))
from src.core.database import initialize_database
from src.features.auth.login import LoginScreen
from src.features.auth.register import RegisterScreen
from src.core.theme import cozy_wrap

def main(page: ft.Page):
    print("App started")
    # Initialize Database
    initialize_database()

    # Page Configuration — cozy & modern
    page.title = "Habio"
    page.padding = 0
    from src.core.theme import BG
    page.bgcolor = BG

    # Basic Routing
    from src.features.dashboard.dashboard import DashboardScreen
    from src.features.social.social_screen import SocialScreen

    def route_change(route):
        print("Route change:", page.route)
        page.controls.clear()
        def add_screen(control):
            page.add(cozy_wrap(control))

        if page.route == "/":
            page.go("/login")
            return

        if page.route == "/login":
            add_screen(LoginScreen(page))
        elif page.route == "/register":
            add_screen(RegisterScreen(page))
        elif page.route == "/dashboard":
            dashboard = DashboardScreen(page)
            add_screen(dashboard)
        elif page.route == "/social":
            social = SocialScreen(page)
            add_screen(social)
        elif page.route == "/store":
            from src.features.store.store_screen import StoreScreen
            store = StoreScreen(page)
            add_screen(store)
        elif page.route == "/credits":
            from src.features.store.credits_screen import CreditsScreen
            credits = CreditsScreen(page)
            add_screen(credits)
        elif page.route == "/profile":
            from src.features.profile.profile_screen import ProfileScreen
            profile = ProfileScreen(page)
            add_screen(profile)
        elif page.route == "/loading":
            from src.features.splash.loading_screen import LoadingScreen
            loading = LoadingScreen(page)
            add_screen(loading)
        elif page.route == "/welcome":
            from src.features.splash.welcome_screen import WelcomeScreen
            welcome = WelcomeScreen(page)
            add_screen(welcome)
        elif page.route == "/inventory":
            from src.features.store.inventory_screen import InventoryScreen
            inventory = InventoryScreen(page)
            add_screen(inventory)
        elif page.route.startswith("/room/"):
            from src.features.room.room_detail_screen import RoomDetailScreen
            try:
                room_id = int(page.route.split("/")[2])
            except Exception:
                room_id = 0
            add_screen(RoomDetailScreen(page, room_id))
        elif page.route == "/room":
            from src.features.room.room_screen import RoomScreen
            room = RoomScreen(page)
            add_screen(room)
        elif page.route == "/wheel":
            from src.features.wheel.wheel_screen import WheelScreen
            wheel = WheelScreen(page)
            add_screen(wheel)
        elif page.route == "/pet":
            from src.features.pet.pet_screen import PetScreen
            pet = PetScreen(page)
            from src.features.room.room_screen import RoomScreen
            room = RoomScreen(page)
            add_screen(ft.Column([pet, room], expand=True))

        page.update()



    page.on_route_change = route_change
    page.route = "/loading"
    route_change(None)

if __name__ == "__main__":
    assets_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    ft.run(main, assets_dir=assets_dir)
