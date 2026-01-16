# Habio Python vs Flutter - missing features/components

This document lists what the Python/Flet app is missing compared to the
Flutter client described in `agent.md`.

-------------------------------------------------------------------------------
Summary of gaps
-------------------------------------------------------------------------------

Auth and account
- Password reset flow (screen + API client + backend support).
- User profile edit flow with validation and persistence.

Realtime data and sync
- Live updates for rooms/habits/shop/user (Flutter uses Firestore streams).
- Conflict handling for offline changes vs server state.
- Background sync scheduling (periodic refresh).

Notifications
- Local notification scheduling (daily wheel reminder).
- Notification permissions flow.

Game and pet visuals
- Flame-style pet visual layer (animated pets in rooms).
- Pet mood/animation feedback based on habit completion.

Inventory and store depth
- Full category models (mascota, alimento, accesorio, decoracion, fondo).
- Mappers and richer inventory/item models.
- Shop catalog UI with bundles and category filtering.
- Equip/unequip and item usage flows.

Rooms and social features
- Room sharing/invites and member management.
- Room ordering and drag/drop reordering.
- Social challenges and group streaks (planned in Flutter docs).

Admin/config tooling
- Admin panel equivalents (config tabs, dialogs, services).
- Config data models (status, pet types, personalities, mechanics).

Media storage
- Image upload/delete flow (Flutter uses Firebase Storage).
- Asset management for user-uploaded habit images.

Testing coverage
- UI/integration tests for main flows (Python side).
- Parity tests for store/inventory and wheel flows.

-------------------------------------------------------------------------------
Flutter components without Python equivalents (high-level)
-------------------------------------------------------------------------------

Auth
- Screens: reset password.
- Use cases and repository layers beyond API calls.

Rooms
- Invite by email, shared rooms, order update.
- Spin wheel dialog tied to room view.

Habits
- Edit habit flow and personality/pet type selectors.

Store + Inventory
- Detailed item models and mappers.
- Real-time balance updates.

Game
- Pet visuals and interactions with a game loop.

Notifications
- Scheduled daily reminder and deep-link routing.

Core/config
- Admin screens and config tabs (shop/pets/notifications/catalog).
- Config services and helpers.

-------------------------------------------------------------------------------
Recommended next steps (MVP parity)
-------------------------------------------------------------------------------

1) Notifications: add a daily wheel reminder and permissions flow.
2) Password reset: add a screen and API endpoint to recover password.
3) Rooms: add room share/invite and ordering.
4) Inventory: add item categories + equip/use flows.
5) Pet visuals: add a simple animated pet widget in dashboard.

