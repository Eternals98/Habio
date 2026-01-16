import os
from playhouse.db_url import connect
from peewee import Model

from app.config import settings

DATABASE_URL = os.getenv("DATABASE_URL", settings.DATABASE_URL)

# Use playhouse.db_url.connect which understands postgres:// and sqlite:///
db = connect(DATABASE_URL)

class BaseModel(Model):
    class Meta:
        database = db


def init_db():
    from app import models
    db.connect(reuse_if_open=True)
    # Apply migrations instead of direct table creation
    try:
        from app.manage_migrations import apply_migrations
        apply_migrations()
    except Exception:
        # fallback to legacy create_tables if migrations fail
        db.create_tables([
            models.User,
            models.Friend,
            models.Room,
            models.Habit,
            models.ShopItem,
            models.InventoryItem,
            models.Gift,
            models.WheelPrize,
        ])

    # Ensure baseline shop items exist
    models.ShopItem.get_or_create(
        name="Ducky Plush",
        defaults=dict(
            description="Soft and cheerful",
            icon_path="pets/ducky_full.png",
            price=120,
            category="pet",
            value=0,
        ),
    )
    models.ShopItem.get_or_create(
        name="Penguin Plush",
        defaults=dict(
            description="Cool and cozy",
            icon_path="pets/penguin_full.png",
            price=120,
            category="pet",
            value=0,
        ),
    )
    models.ShopItem.get_or_create(
        name="Teddy Plush",
        defaults=dict(
            description="Classic cuddle",
            icon_path="pets/teddy_full.png",
            price=150,
            category="pet",
            value=0,
        ),
    )
    models.ShopItem.get_or_create(
        name="Room Base",
        defaults=dict(
            description="Starter room decor",
            icon_path="room_icons/room_base.svg",
            price=80,
            category="decoration",
            value=0,
        ),
    )

    # Ensure baseline wheel prizes exist
    models.WheelPrize.get_or_create(
        name="50 HabiPoints",
        defaults=dict(prize_type="coins", value=50, weight=10),
    )
    models.WheelPrize.get_or_create(
        name="100 HabiPoints",
        defaults=dict(prize_type="coins", value=100, weight=6),
    )
    models.WheelPrize.get_or_create(
        name="200 HabiPoints",
        defaults=dict(prize_type="coins", value=200, weight=3),
    )
    for item in models.ShopItem.select().limit(3):
        models.WheelPrize.get_or_create(
            name=item.name,
            defaults=dict(
                prize_type="item",
                value=item.id,
                icon_path=item.icon_path,
                weight=2,
            ),
        )

if __name__ == "__main__":
    init_db()
