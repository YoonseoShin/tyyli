"""App-level data types shared by screens and services.

Clothing items and the style profile live in `storage.jac`. Calendar events
are also persisted locally by `calendar_service.jac`; the remaining types are
produced by weather, recommendation, and chat services.
"""


obj:pub WeatherInfo {
    has city: str = "",
        condition: str = "",
        temperature_f: int = 0,
        high_f: int = 0,
        low_f: int = 0,
        precipitation_chance: int = 0,
        is_placeholder: bool = True;
}


obj:pub CalendarEvent {
    has event_id: str,
        title: str,
        date: str,
        start_time: str = "",
        kind: str = "other",
        formality: int = 2,
        is_major: bool = True,
        recurrence: str = "one_time",
        excluded_dates: list[str] = [];
}


obj:pub OutfitExplanation {
    has color: str = "",
        mood: str = "",
        weather: str = "",
        plans: str = "",
        personal: str = "";
}


obj:pub Outfit {
    has outfit_id: str,
        date: str,
        style_name: str = "",
        reason: str = "",
        description: str = "",
        color_reason: str = "",
        mood_reason: str = "",
        weather_reason: str = "",
        plan_reason: str = "",
        personal_reason: str = "",
        clothing_item_ids: list[str] = [],
        event_title: str = "",
        match_reasons: list[str] = [],
        confidence: int = 0,
        # The stylist's concise note (DESIGN_SYSTEM.md 9). Empty on picks saved
        # before these existed; the UI then falls back to style_name and the
        # first reason above.
        headline: str = "",
        summary: str = "",
        keywords: list[str] = [];
}


obj:pub ShopItem {
    has title: str = "",
        price: str = "",
        source: str = "",
        link: str = "",
        thumbnail: str = "",
        reason: str = "";
}


obj:pub ChatMessage {
    has role: str,
        text: str,
        clothing_item_ids: list[str] = [],
        shop_items: list[ShopItem] = [];
}


obj:pub ChatSession {
    has session_id: str,
        messages: list[ChatMessage] = [];
}


# One look the user marked as "Wearing Today", kept in the History tab.
obj:pub HistoryEntry {
    has entry_id: str,
        date: str,
        style_name: str = "",
        clothing_item_ids: list[str] = [],
        event_title: str = "",
        formality_label: str = "",
        temperature_f: int = 0,
        created_at: str = "";
}
