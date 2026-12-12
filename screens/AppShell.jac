"""App shell: loads data, gates on onboarding, and switches between screens.

Navigation is plain state: `tab` is the bottom-tab screen and `route` is a
full-screen page opened on top.
"""
import from "@jac/mobui" { Keyboard, Platform, Text, View }
import from ..components.StyleProfileOnboarding { StyleProfileOnboarding }
import from ..components.TabBar { TabBar }
import from ..models { CalendarEvent, ChatMessage, ChatSession, HistoryEntry, Outfit, WeatherInfo }
import from ..photo_storage { clear_clothing_photos }
import from ..services.ai_outfit_service { request_ai_outfit_recommendations }
import from ..services.calendar_service { add_manual_events, clear_week_events, events_on, get_week_events, remove_event_occurrence, save_week_events }
import from ..services.chat_service { send_chat_message }
import from ..services.chat_session_store { load_chat_sessions, new_chat_id, save_chat_sessions }
import from ..services.dates { date_key }
import from ..services.history_store { clear_history, delete_history_entry, load_history, save_history_entry }
import from ..services.outfit_pick_store { clear_daily_outfit_picks, load_daily_outfit_picks, save_daily_outfit_picks }
import from ..services.outfit_service { build_picks }
import from ..services.weather_service { get_today_weather }
import from ..storage { LocalUserData, StyleProfile, clear_local_data, load_local_data, save_profile }
import from ..ui.kit { ui }
import from .CalendarScreen { CalendarScreen }
import from .ChatScreen { ChatScreen }
import from .ClosetScreen { ClosetScreen }
import from .HistoryScreen { HistoryScreen }
import from .HomeScreen { HomeScreen }
import from .OutfitsScreen { OutfitsScreen }
import from .ProfileScreen { ProfileScreen }


# Screens that show the bottom nav bar. "outfits" (Outfit Picks) is opened from
# Home rather than the bar, so the bar highlights Home while it is open.
glob TAB_IDS: list[str] = ["home", "closet", "outfits", "chat", "history", "profile"];
glob API_HEALTH_URL: str = "https://tyyli-api.onrender.com/openapi.json";


# Render's free service may be asleep after a period of inactivity. Start one
# harmless request as soon as the app opens, without making local data wait for
# it. By the time the user reaches an AI action, the API is usually awake.
async def prewarm_api {
    try {
        response = await fetch(API_HEALTH_URL);
        print("[api] prewarm " + str(response.status));
    } except Exception as e {
        # Offline use and local storage must keep working when the API is down.
        print("[api] prewarm skipped: " + str(e));
    }
}


def:pub AppShell -> JsxElement {
    has data: LocalUserData = LocalUserData(),
        loaded: bool = False,
        load_error: str = "",
        weather: WeatherInfo | None = None,
        events: list[CalendarEvent] = [],
        tab: str = "home",
        route: str = "",
        chat_sessions: list[ChatSession] = [],
        active_chat_id: str = "",
        pending_chat_ids: list[str] = [],
        chats_loaded: bool = False,
        chat_error: str = "",
        resetting: bool = False,
        chat_writes: Ref[any] = Ref(),
        regenerating: bool = False,
        outfit_variation: int = 0,
        pick_index: int = 0,
        ai_picks: list[Outfit] = [],
        looks: list[HistoryEntry] = [],
        temperature_unit: str = "F",
        keyboard_height: float = 0.0;

    async def reload {
        try {
            data = await load_local_data();
            temperature_unit = data.profile.temperature_unit if data.profile is not None else "F";
            load_error = "";
        } except Exception as e {
            load_error = "Could not load your data: " + str(e);
        }
        loaded = True;
    }

    # Claude only runs after the user taps Generate or Regenerate.
    async def refresh_recommendations(variation: int) {
        if not build_picks(data.clothes, data.profile, weather, events, variation) { return; }
        load_error = "";
        try {
            generated = await request_ai_outfit_recommendations(data.clothes, data.profile, weather, events, looks, variation);
            if generated {
                ai_picks = generated;
                outfit_variation = variation;
                await save_daily_outfit_picks(date_key(0), variation, generated);
            } else {
                load_error = "Could not generate outfit picks. Try again.";
            }
        } except Exception as e {
            load_error = "Could not generate outfit picks: " + str(e);
        }
    }

    async def load_saved_recommendations {
        saved = await load_daily_outfit_picks(date_key(0));
        ai_picks = saved.outfits;
        outfit_variation = saved.variation;
    }

    def start_new_chat {
        active_chat_id = new_chat_id();
    }

    async def load_chats {
        chat_error = "";
        try {
            chat_sessions = await load_chat_sessions();
            active_chat_id = chat_sessions[0].session_id if chat_sessions else new_chat_id();
            chats_loaded = True;
        } except Exception {
            chat_error = "Could not load your saved chats. Try again.";
        }
    }

    # Apply changes in order so a reply or deletion uses the latest saved list.
    async def write_chats(update: Callable[[list[ChatSession]], list[ChatSession]]) {
        async def write {
            current = chat_sessions;
            updated = update(current);
            if updated is current { return; }
            await save_chat_sessions(updated);
            chat_sessions = updated;
        }
        previous = chat_writes.current;
        next_write = previous.then(write, write) if previous is not None else write();
        chat_writes.current = next_write;
        await next_write;
    }

    async can with entry {
        prewarm_api();
        # While the keyboard is up, the shell shrinks by its height and the tab
        # bar hides, so text inputs on every screen stay visible above it.
        if Platform.OS != "web" {
            show_event = "keyboardWillShow" if Platform.OS == "ios" else "keyboardDidShow";
            hide_event = "keyboardWillHide" if Platform.OS == "ios" else "keyboardDidHide";
            Keyboard.addListener(show_event, lambda (e: any) { keyboard_height = e.endCoordinates.height; });
            Keyboard.addListener(hide_event, lambda (e: any) { keyboard_height = 0.0; });
        }
        await load_chats();
        await reload();
        try {
            looks = await load_history();
        } except Exception {}
        weather = await get_today_weather();
        events = await get_week_events();
        try {
            await load_saved_recommendations();
        } except Exception {
            ai_picks = [];
            outfit_variation = 0;
        }
    }

    def navigate(target: str) {
        if target in TAB_IDS {
            tab = target;
            route = "";
        } else {
            route = target;
        }
    }

    async def toggle_temperature_unit {
        if data.profile is None { return; }
        profile = data.profile;
        next_unit = "C" if temperature_unit != "C" else "F";
        temperature_unit = next_unit;
        profile.temperature_unit = next_unit;
        await save_profile(profile);
    }

    async def update_today_events(updated: list[CalendarEvent]) {
        today = date_key(0);
        shown_today = events_on(events, today);
        shown_ids = [event.event_id for event in shown_today];
        updated_ids = [event.event_id for event in updated];
        stored_ids = [event.event_id for event in events];
        next_events: list[CalendarEvent] = [];
        for event in events {
            if event.event_id in shown_ids and event.event_id not in updated_ids {
                next_events = remove_event_occurrence(next_events + [event], event.event_id, today);
            } else {
                next_events.append(event);
            }
        }
        next_events = next_events + [event for event in updated if event.event_id not in stored_ids];
        events = next_events;
        try {
            await save_week_events(events);
            load_error = "";
        } except Exception as e {
            load_error = "Could not save the test schedule: " + str(e);
        }
    }

    async def add_event(title: str, date: str, start_time: str, kind: str, formality: int, recurrence: str, is_major: bool = True) {
        events = add_manual_events(events, title, date, start_time, kind, formality, recurrence, is_major);
        try {
            await save_week_events(events);
            load_error = "";
        } except Exception as e {
            load_error = "Could not save the test schedule: " + str(e);
        }
    }

    async def remove_occurrence(event_id: str, date: str) {
        events = remove_event_occurrence(events, event_id, date);
        try {
            await save_week_events(events);
            load_error = "";
        } except Exception as e {
            load_error = "Could not save the test schedule: " + str(e);
        }
    }

    async def remove_event_rule(event_id: str) {
        events = [event for event in events if event.event_id != event_id];
        try {
            await save_week_events(events);
            load_error = "";
        } except Exception as e {
            load_error = "Could not save the test schedule: " + str(e);
        }
    }

    async def delete_chats(session_id: str | None) -> bool {
        if resetting or not chats_loaded { return False; }
        chat_error = "";
        try {
            await write_chats(lambda (current: list[ChatSession]) {
                return [] if session_id is None else [session for session in current if session.session_id != session_id];
            });
            if session_id is None or session_id == active_chat_id { start_new_chat(); }
            return True;
        } except Exception {
            chat_error = "Could not delete the chat history. Try again.";
            return False;
        }
    }

    # Remove every piece of user-created data and return to first-run onboarding.
    # The installation ID and App Attest key stay intact because they secure API
    # access rather than representing user content.
    async def reset_app_data {
        if resetting { return; }
        resetting = True;
        load_error = "";
        try {
            await write_chats(lambda (_current: list[ChatSession]) { return []; });
            start_new_chat();
            chats_loaded = True;
            chat_error = "";
            await clear_week_events();
            await clear_history();
            await clear_daily_outfit_picks();
            await clear_clothing_photos();
            await clear_local_data();

            data = LocalUserData();
            events = [];
            ai_picks = [];
            looks = [];
            outfit_variation = 0;
            pick_index = 0;
            temperature_unit = "F";
            regenerating = False;
            route = "";
            tab = "home";
        } except Exception as e {
            load_error = "Could not reset all app data: " + str(e);
        } finally {
            resetting = False;
        }
    }

    def open_pick(index: int) {
        pick_index = index;
        tab = "outfits";
        route = "";
    }

    async def generate_first_outfits {
        if regenerating { return; }
        regenerating = True;
        pick_index = 0;
        try {
            await refresh_recommendations(0);
        } finally {
            regenerating = False;
        }
    }

    async def regenerate_outfits {
        if regenerating { return; }
        regenerating = True;
        next_variation = outfit_variation + 1;
        outfit_variation = next_variation;
        pick_index = 0;
        try {
            await refresh_recommendations(next_variation);
        } finally {
            regenerating = False;
        }
    }

    # "Wearing Today": log the look in History (one entry per day).
    async def wear(outfit: Outfit) {
        entry_today = HistoryEntry(
            entry_id="look-" + date_key(0) + "-" + str(Date.now()),
            date=date_key(0),
            style_name=outfit.style_name,
            clothing_item_ids=outfit.clothing_item_ids,
            event_title=outfit.event_title,
            formality_label=outfit.match_reasons[1] if len(outfit.match_reasons) > 1 else "",
            temperature_f=weather.temperature_f if weather is not None else 0,
            created_at=str(Date.now())
        );
        try {
            looks = await save_history_entry(entry_today);
        } except Exception as e {
            load_error = "Could not save to history: " + str(e);
        }
    }

    async def remove_look(look_id: str) {
        try {
            looks = await delete_history_entry(look_id);
        } except Exception as e {
            load_error = "Could not update history: " + str(e);
        }
    }

    async def finish_onboarding(profile: StyleProfile) {
        data = await save_profile(profile);
        temperature_unit = profile.temperature_unit;
        route = "";
        tab = "home";
    }

    async def complete_chat_reply(session_id: str, history: list[ChatMessage]) {
        try {
            if resetting or session_id not in [session.session_id for session in chat_sessions] { return; }
            reply: ChatMessage;
            try {
                turns = [message for message in history if message.role != "error"];
                reply = await send_chat_message(turns, data.clothes, data.profile, weather, events);
            } except Exception {
                reply = ChatMessage(role="error", text="The stylist couldn't reply. Edit and resend your message to try again.");
            }
            await write_chats(lambda (current: list[ChatSession]) {
                # A chat may be deleted while the stylist is replying.
                if session_id not in [session.session_id for session in current] { return current; }
                completed = ChatSession(session_id=session_id, messages=history + [reply]);
                return [completed if session.session_id == session_id else session for session in current];
            });
        } except Exception {
            chat_error = "Could not save the stylist's reply. Try sending your message again.";
        } finally {
            pending_chat_ids = [chat_id for chat_id in pending_chat_ids if chat_id != session_id];
        }
    }

    async def send_message(session_id: str, text: str, edit_index: int | None) -> bool {
        if not chats_loaded or resetting or not text or session_id != active_chat_id or session_id in pending_chat_ids { return False; }
        pending_chat_ids = pending_chat_ids + [session_id];
        chat_error = "";
        saved = [session for session in chat_sessions if session.session_id == session_id];
        history = saved[0].messages if saved else [];
        if edit_index is not None { history = history[:edit_index]; }
        history = history + [ChatMessage(role="user", text=text)];
        try {
            updated = ChatSession(session_id=session_id, messages=history);
            await write_chats(lambda (current: list[ChatSession]) {
                return [updated] + [session for session in current if session.session_id != session_id];
            });
        } except Exception {
            pending_chat_ids = [chat_id for chat_id in pending_chat_ids if chat_id != session_id];
            chat_error = "Could not save your message. Try again.";
            return False;
        }
        complete_chat_reply(session_id, history);
        return True;
    }

    if not loaded {
        return <View style={[ui.screen, {"alignItems": "center", "justifyContent": "center"}]}>
            <Text style={ui.muted}>Loading...</Text>
        </View>;
    }

    # First launch (no saved profile) or "Redo style quiz".
    if data.profile is None or route == "onboarding" {
        return <StyleProfileOnboarding initial={data.profile} on_finish={lambda (p: StyleProfile) { finish_onboarding(p); }} on_cancel={lambda { route = ""; }}/>;
    }

    if route == "calendar" {
        return <View style={ui.app}>
            {(<View style={ui.safeAreaBleed} pointerEvents="none"/>) if Platform.OS != "web" else None}
            <CalendarScreen
                events={events}
                on_add_event={lambda (title: str, date: str, start_time: str, kind: str, formality: int, recurrence: str, is_major: bool) { add_event(title, date, start_time, kind, formality, recurrence, is_major); }}
                on_remove_occurrence={lambda (event_id: str, date: str) { remove_occurrence(event_id, date); }}
                on_remove_recurring_rule={lambda (event_id: str) { remove_event_rule(event_id); }}
                on_back={lambda { route = ""; }}
            />
        </View>;
    }

    today_events = events_on(events, date_key(0));
    picks = ai_picks;
    can_generate = bool(build_picks(data.clothes, data.profile, weather, events, 0));
    unit = temperature_unit;
    # The pieces logged for today, so Outfit Picks can show "Saved to History".
    worn_today = [",".join(sorted(l.clothing_item_ids)) for l in looks if l.date == date_key(0)];

    return <View style={ui.app}>
        {#* Paints the safe-area strips the generated native shell leaves white. *#}
        {(<View style={ui.safeAreaBleed} pointerEvents="none"/>) if Platform.OS != "web" else None}
        {(<Text style={[ui.muted, {"padding": 16}]}>{load_error}</Text>) if load_error else None}
        <View style={ui.flex1}>
            {(<HomeScreen
                weather={weather}
                today_events={today_events}
                picks={picks}
                clothes={data.clothes}
                can_generate={can_generate}
                generating={regenerating}
                on_navigate={lambda (t: str) { navigate(t); }}
                on_open_pick={lambda (i: int) { open_pick(i); }}
                on_generate={lambda { generate_first_outfits(); }}
                on_events_change={lambda (updated: list[CalendarEvent]) { update_today_events(updated); }}
                on_add_event={lambda (title: str, date: str, start_time: str, kind: str, formality: int, recurrence: str, is_major: bool) { add_event(title, date, start_time, kind, formality, recurrence, is_major); }}
                temperature_unit={unit}
                on_toggle_unit={lambda { toggle_temperature_unit(); }}
            />) if tab == "home" else None}
            {(<ClosetScreen clothes={data.clothes} on_changed={lambda { reload(); }}/>) if tab == "closet" else None}
            {(<OutfitsScreen
                picks={picks}
                selected={pick_index}
                clothes={data.clothes}
                weather={weather}
                temperature_unit={unit}
                worn_today_key={worn_today[0] if worn_today else ""}
                regenerating={regenerating}
                on_select={lambda (i: int) { pick_index = i; }}
                on_regenerate={lambda { regenerate_outfits(); }}
                on_wear={lambda (o: Outfit) { wear(o); }}
                on_back={lambda { navigate("home"); }}
            />) if tab == "outfits" else None}
            {(<ChatScreen
                sessions={chat_sessions}
                active_id={active_chat_id}
                sending={active_chat_id in pending_chat_ids}
                ready={chats_loaded and not resetting}
                error={chat_error}
                clothes={data.clothes}
                keyboard_height={keyboard_height}
                on_new={start_new_chat}
                on_open={lambda (session_id: str) { active_chat_id = session_id; }}
                on_delete={delete_chats}
                on_send={send_message}
                on_retry={load_chats}
            />) if tab == "chat" else None}
            {(<HistoryScreen looks={looks} clothes={data.clothes} temperature_unit={unit} on_delete={lambda (look_id: str) { remove_look(look_id); }}/>) if tab == "history" else None}
            {(<ProfileScreen profile={data.profile} on_edit_profile={lambda { route = "onboarding"; }} on_reset={lambda { reset_app_data(); }}/>) if tab == "profile" else None}
        </View>
        {(<TabBar active={"home" if tab == "outfits" else tab} on_select={lambda (t: str) { navigate(t); }}/>) if keyboard_height <= 0 else None}
    </View>;
}
