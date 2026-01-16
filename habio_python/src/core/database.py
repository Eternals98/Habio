from peewee import SqliteDatabase, Model
from playhouse.db_url import connect
import os

# Choose DB: if DATABASE_URL is set, connect to that (Postgres), otherwise fallback to local sqlite
DATABASE_URL = os.getenv("DATABASE_URL")
if DATABASE_URL:
    db = connect(DATABASE_URL)
else:
    # Ensure the database file is stored in a proper location
    DB_PATH = os.getenv("HABIO_DB_PATH", "habio.db")
    db = SqliteDatabase(DB_PATH)

class BaseModel(Model):
    class Meta:
        database = db


def initialize_database():
    from src.models.user import User, Friend
    from src.models.habit import Habit
    from src.models.inventory import ShopItem, InventoryItem, Gift
    from src.models.room import Room
    
    db.connect(reuse_if_open=True)
    db.create_tables([User, Friend, Habit, ShopItem, InventoryItem, Gift, Room])

    # Ensure baseline shop items exist
    ShopItem.get_or_create(
        name="Ducky Plush",
        defaults=dict(
            description="Soft and cheerful",
            icon_path="pets/ducky_full.png",
            price=120,
            category="pet",
            value=0,
        ),
    )
    ShopItem.get_or_create(
        name="Penguin Plush",
        defaults=dict(
            description="Cool and cozy",
            icon_path="pets/penguin_full.png",
            price=120,
            category="pet",
            value=0,
        ),
    )
    ShopItem.get_or_create(
        name="Teddy Plush",
        defaults=dict(
            description="Classic cuddle",
            icon_path="pets/teddy_full.png",
            price=150,
            category="pet",
            value=0,
        ),
    )
    ShopItem.get_or_create(
        name="Room Base",
        defaults=dict(
            description="Starter room decor",
            icon_path="room_icons/room_base.svg",
            price=80,
            category="decoration",
            value=0,
        ),
    )
