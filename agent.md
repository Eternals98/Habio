# Habio project guide (Flutter + Server + Python migration)

This repository contains the original Flutter/Dart mobile app, a FastAPI backend,
and a Python/Flet migration. The sections below first document everything except
`habio_python/`, then the Python app is documented separately as requested.

-------------------------------------------------------------------------------
PART 1: Flutter/Dart app + backend + infra (excluding habio_python/)
-------------------------------------------------------------------------------

Overview
- Habio is a gamified habit tracker where users create themed rooms, complete
  habits, and care for a pet. Progress unlocks rewards and cosmetics.
- The original client is a Flutter app that uses Firebase for auth and data.
- A separate FastAPI server exists for a non-Firebase backend, used by the
  Python client and available for future integrations.

Top-level layout (no habio_python)
- `lib/`: Flutter source code (features, core, routes, theme, game)
- `assets/`: images (pets, room icons, logo), plus other asset folders
- `server/`: FastAPI + Peewee backend with routers, models, tests
- `android/`, `ios/`, `web/`, `windows/`, `linux/`, `macos/`: Flutter platforms
- `bricks/`: Mason feature template for Flutter feature scaffolding
- `docker-compose.yml`: Postgres + API + Adminer stack (used with the Python/Flet
  migration and FastAPI server, not the Flutter client)
- `pubspec.yaml`: Flutter dependencies and assets registration
- `firebase.json` and `android/app/google-services.json`: Firebase config

Flutter app architecture (lib/)
- Entry point: `lib/main.dart`
  - Initializes Firebase and Local Notifications.
  - Sets up an auth state listener to schedule a daily wheel reminder.
  - Runs `MaterialApp.router` with GoRouter routes.
- Routing: `lib/core/routes/app_routes.dart`
  - Uses `go_router` with an auth guard.
  - Public routes: splash, login/register, reset password, admin panel.
  - Private routes: home, profile, room details, store, inventory.
- State management:
  - Riverpod providers/controllers per feature.
  - Data -> Domain -> Application -> Presentation layering per feature.
- Firebase usage:
  - Auth: `firebase_auth` in `lib/main.dart` and auth screens.
  - Firestore data sources for rooms, habits, user profiles, and shop.
  - Storage service for habit images via Firebase Storage.
- Notifications:
  - `features/notification/data/notification_services.dart` wires
    `flutter_local_notifications` and daily reminders.
- Game module:
  - `features/game/` uses Flame to render pets for a room.
  - Components include pet visuals, trackers, and background.

Key Flutter feature modules (non-exhaustive)
- `features/auth/`: login, register, reset password, controllers and repository.
  - Components: `login_screen.dart`, `register_screen.dart`,
    `reset_password_screen.dart`, `login_form.dart`, `register_form.dart`,
    `logout_button.dart`, `auth_controller.dart`, `auth_providers.dart`,
    `auth_user.dart`, `auth_repository.dart`, `auth_repository_impl.dart`,
    `firebase_auth_datasource.dart`, `firebase_auth_user_model.dart`,
    `firebase_user_mapper.dart`, `login_case_use_case.dart`,
    `register_use_case.dart`, `reset_password_use_case.dart`.
- `features/user/`: user profile entity/model, Firestore datasource, controllers.
  - Components: `user_profile_screen.dart`, `user_profile_form.dart`,
    `user_controller.dart`, `user_provider.dart`, `user_profile_model.dart`,
    `user_firebase_datasource.dart`, `user_profile.dart`,
    `user_repository.dart`, `user_repository_impl.dart`,
    `user_profile_mapper.dart`, `get_user_profile_use_case.dart`,
    `update_user_profile_use_case.dart`.
- `features/room/`: rooms CRUD, room detail view, invite flow, reorder support.
  - Components: `home_screen.dart`, `room_detail_screen.dart`,
    `room_details_header.dart`, `room_carousel.dart`, `room_card.dart`,
    `create_room_dialog.dart`, `room_controller.dart`, `room_providers.dart`,
    `room_firestore_datasource.dart`, `room_model.dart`, `room_mapper.dart`,
    `room_repository.dart`, `room_repository_impl.dart`, `room_services.dart`,
    `room.dart`, `spin_wheel_dialog.dart`.
- `features/habit/`: habit entities, Firestore datasource, create/edit/complete.
  - Components: `create_habit_screen.dart`, `edit_habit_screen.dart`,
    `habit_form.dart`, `pet_type_selector.dart`, `personality_selector.dart`,
    `habit_controller.dart`, `habit_provider.dart`, `habit_datasource.dart`,
    `habit.dart`, `habit_repository.dart`, `habit_repository_impl.dart`,
    `habit_model.dart`, `habit_mapper.dart`, `habit.services.dart`.
- `features/store/`: shop catalog, purchase flow, inventory updates, transactions.
  - Components: `shop_screen.dart`, `item_list.dart`, `shop_provider.dart`,
    `shop_datasource.dart`, `shop_item_model.dart`, `catalogo_item_model.dart`,
    `shop_item.dart`, `store_repository.dart`, `shop_repository_impl.dart`.
- `features/inventary/`: inventory models and views (spelling kept as in repo).
  - Components: `inventary_screen.dart`, `item_list.dart`,
    `inventary_controller.dart`, `inventary_provider.dart`, `items.dart`,
    `inventory.dart`, `items_model.dart`, `inventory_model.dart`,
    `mascota_model.dart`, `alimento_model.dart`, `accesorio_model.dart`,
    `decoracion_model.dart`, `fondo_model.dart`, `item_mapper.dart`,
    `inventary_mapper.dart`, `inventary_datasource.dart`,
    `inventory_repository_impl.dart`, `obtener_inventario_use_case.dart`,
    `agregar_objeto_use_case.dart`, `botar_objeto_use_case.dart`.
- `features/notification/`: local notification scheduling and payload handling.
  - Components: `notification_screen.dart`, `notification_controller.dart`,
    `notification_services.dart`, `notificacion.dart`.
- `features/splash/`: splash screen and app entry UI.
  - Components: `splash_screen.dart`.
- `features/navigation/`: bottom nav and shared shell.
  - Components: `custom_bottom_nav_bar.dart`, `app_bar_actions.dart`,
    `navigation_shell.dart`.
- `features/game/`: pet visualization and habit-related game elements.
  - Components: `habio_game.dart`, `game_background.dart`,
    `game_components.dart`, `pet_visual.dart`, `pet_tracker.dart`,
    `pet_anim.dart`, `speech_bubble_component.dart`, `message_cache.dart`.
- `core/`: theme, routes, services, config models/providers.
  - Components: `app_routes.dart`, `go_router_refresh.dart`, `theme.dart`,
    `app_colors.dart`, `firebase_service.dart`, `storage_service.dart`,
    `sizes.dart`, `constants.dart`, `config_provider.dart`,
    `config_repository.dart`, `config_repository_impl.dart`,
    `status_model.dart`, `pet_type_model.dart`, `personality_model.dart`,
    `mechanic_model.dart`, `status_helper.dart`, `shop_service.dart`,
    `pet_type_service.dart`, `item_service.dart`, `admin_screen.dart`,
    `shop_tab.dart`, `pets_tab.dart`, `notification_tab.dart`,
    `catalogo_tab.dart`, `shop_item_dialog.dart`, `pet_types_dialog.dart`.

Mason feature template
- `bricks/feature_brick/` provides a standard feature folder structure:
  `domain/`, `data/`, `application/`, `presentation/`.
- Run `mason make feature_brick -o lib/features/` to scaffold new features.

Backend (server/)
- Stack: FastAPI + Peewee ORM.
- Entry point: `server/app/main.py`
  - Registers routers for auth, habits, rooms, shop, wheel, pet, gifts.
- Config: `server/app/config.py`
  - Reads `DATABASE_URL`, `SECRET_KEY`, token expiry minutes.
  - Defaults to SQLite if env is not set.
- Database init: `server/app/db.py`
  - Connects via `playhouse.db_url.connect`.
  - Applies migrations if available, else creates tables.
  - Seeds default shop items and wheel prizes.
- Models: `server/app/models.py`
  - User, Friend, Room, Habit, ShopItem, InventoryItem, Gift, WheelPrize.
- Auth: `server/app/auth.py`
  - Password hashing, JWT creation, token verification, register/login.
- Routers (core behavior)
  - `auth`: register/login/me with JWT.
  - `habits`: list/create/complete/delete; rewards XP and coins.
  - `rooms`: list/create rooms.
  - `shop`: list items, buy items, list inventory.
  - `wheel`: list prizes, spin weighted roulette.
  - `pet`: list personalities, set personality, chat (optional Groq).
  - `gifts`: send/claim gifts, list received gifts.
- Migrations: `server/app/manage_migrations.py` and `server/app/migrations/`.
- Tests: `server/tests/` includes auth, rooms, habits, shop, wheel, gifts.

Assets (shared)
- Flutter assets live in `assets/` and are registered in `pubspec.yaml`.
- Pet images and room icons are used by both the Flutter app and the server shop
  items (via `icon_path`).

-------------------------------------------------------------------------------
PART 2: Python/Flet migration (habio_python/)
-------------------------------------------------------------------------------

Purpose
- A migration from Flutter/Dart to Python using Flet to simplify development
  while keeping similar features and flows.
- Uses the FastAPI server for online mode, with local SQLite fallback.

Python app layout
- `habio_python/src/main.py`: Flet entry point and manual routing.
- `habio_python/src/core/`:
  - `database.py`: Peewee DB init and optional `DATABASE_URL` override.
  - `session.py`: stores JWT in `.habio_session.json` at repo root.
  - `theme.py`: shared UI theme helpers.
- `habio_python/src/models/`:
  - `user.py`, `habit.py`, `room.py`, `inventory.py`: local ORM models.
- `habio_python/src/services/http_client.py`:
  - Base URL from `HABIO_API_URL` or `API_URL`.
  - Automatic bearer token headers and API error handling.
- `habio_python/src/features/`:
  - `auth/`: login/register flows and API integration.
    - Components: `login.py`, `register.py`, `auth_controller.py`,
      `auth_repository.py`.
  - `dashboard/`: main screen with rooms and habits.
    - Components: `dashboard.py`.
  - `habits/`: controller and repository (API + fallback local DB).
    - Components: `habit_controller.py`, `habit_repository.py`.
  - `room/`: list/create rooms, room detail screen.
    - Components: `room_screen.py`, `room_detail_screen.py`,
      `room_repository.py`.
  - `store/`: shop, inventory, and credits screens.
    - Components: `store_screen.py`, `inventory_screen.py`, `credits_screen.py`,
      `store_repository.py`.
  - `social/`: gifts and friends flows.
    - Components: `social_screen.py`, `social_controller.py`,
      `social_repository.py`.
  - `wheel/`: roulette screen and API integration.
    - Components: `wheel_screen.py`, `wheel_repository.py`.
  - `pet/`: chat and personality selection.
    - Components: `pet_screen.py`, `pet_repository.py`.
  - `profile/`: user profile screen.
    - Components: `profile_screen.py`.
  - `splash/`: loading and welcome screens.
    - Components: `loading_screen.py`, `welcome_screen.py`.

Routing flow (Flet)
- `main.py` defines `page.on_route_change` and renders screens by route:
  `/login`, `/register`, `/dashboard`, `/social`, `/store`, `/inventory`,
  `/room/:id`, `/room`, `/wheel`, `/pet`, `/profile`, `/loading`, `/welcome`.
- The router uses `cozy_wrap()` from `core/theme.py` for consistent layout.

Data and persistence (Python)
- Online mode:
  - Repositories call the FastAPI server endpoints.
  - `AuthController` fetches `/auth/me` and syncs a local user row.
- Offline fallback:
  - If the API fails, controllers use local Peewee models.
  - `HabitController` is the main example of API-first + local fallback.
- Local DB seeding:
  - `core/database.py` creates tables and inserts default shop items.

Assets for Flet
- `habio_python/assets/` contains images and lottie assets.
- `habio_python/tools/sync_assets.py` copies assets from root `assets/`.

Tests and verification
- `habio_python/tests/test_integration_auth.py` validates auth API flows.
- `habio_python/verify_logic.py` is a quick local logic sanity script.

How to run the Python app (local)
1. Install deps: `pip install -r habio_python/requirements.txt`
2. Run: `python habio_python/src/main.py`

How to build with Flet
- Install build tools: `pip install flet[build]`
- Build APK: `flet build apk`
- Build IPA (macOS): `flet build ipa`

Notes for contributors
- The Flutter client is Firebase-first; the Python client is API-first.
- The FastAPI server is the shared API surface for the Python app.
- If you add fields to server models, update Python models and screens to match.
Docker and local dev (Python stack)
- `docker-compose.yml` starts Postgres, FastAPI API, and Adminer UI.
- Default endpoints: API on `http://localhost:8000`, Adminer on `:8080`.
- `server/README.md` and `HABIO_DOCS.md` describe env setup and test flow.
