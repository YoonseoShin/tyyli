"""Local history for the stylist's conversations."""
import from "@react-native-async-storage/async-storage" { default as AsyncStorage }
import from ..models { ChatMessage, ChatSession, ShopItem }


glob CHAT_SESSIONS_KEY: str = "@tyyli/chat-sessions/v1";


def:pub new_chat_id -> str {
    return "chat-" + str(Date.now()) + "-" + str(Math.floor(Math.random() * 1000000000));
}


def _shop_item(raw: dict[str, any]) -> ShopItem {
    return ShopItem(
        title=raw["title"], price=raw["price"], source=raw["source"],
        link=raw["link"], thumbnail=raw["thumbnail"], reason=raw["reason"]
    );
}


def _message(raw: dict[str, any]) -> ChatMessage {
    return ChatMessage(
        role=raw["role"],
        text=raw["text"],
        clothing_item_ids=raw["clothing_item_ids"],
        shop_items=[_shop_item(item as dict[str, any]) for item in raw["shop_items"]]
    );
}


async def:pub load_chat_sessions -> list[ChatSession] {
    raw: str | None = await AsyncStorage.getItem(CHAT_SESSIONS_KEY);
    if raw is None { return []; }
    sessions = JSON.parse(raw) as list[dict[str, any]];
    return [ChatSession(
        session_id=session["session_id"],
        messages=[_message(message as dict[str, any]) for message in session["messages"]]
    ) for session in sessions];
}


async def:pub save_chat_sessions(sessions: list[ChatSession]) {
    if not sessions {
        await AsyncStorage.removeItem(CHAT_SESSIONS_KEY);
        return;
    }
    await AsyncStorage.setItem(CHAT_SESSIONS_KEY, JSON.stringify(sessions));
}
