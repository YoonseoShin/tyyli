"""Chat with the styling assistant."""
import from "@jac/mobui" { ActivityIndicator, Image, Keyboard, Linking, Platform, Pressable, ScrollView, Text, TextInput, View }
import from ..components.AppIcon { AppIcon }
import from ..components.Button { Button }
import from ..models { ChatMessage, ChatSession }
import from ..photo_storage { resolve_clothing_image_uri }
import from ..storage { ClothingItem }
import from ..ui.kit { C, ui }


glob SUGGESTIONS: list[str] = [
    "What should I wear tonight?",
    "Put together an outfit for class tomorrow",
    "How do I style my favourite jacket?",
    "What should I buy next?"
];


def chat_title(session: ChatSession) -> str {
    return session.messages[0].text.split("\n")[0][:72];
}


def ChatHistory(
    sessions: list[ChatSession],
    active_id: str,
    on_open: Callable[[str], None],
    on_delete: Callable[[str | None], bool]
) -> JsxElement {
    has confirming: bool = False,
        delete_id: str | None = None,
        deleting: bool = False;

    def ask_to_delete(session_id: str | None) {
        delete_id = session_id;
        confirming = True;
    }

    async def confirm_deletion {
        if deleting { return; }
        deleting = True;
        try {
            if await on_delete(delete_id) { confirming = False; }
        } finally {
            deleting = False;
        }
    }

    delete_matches = [session for session in sessions if session.session_id == delete_id];
    delete_title = "Delete all chats?" if delete_id is None else (
        "Delete “" + chat_title(delete_matches[0]) + "”?" if delete_matches else "Delete this chat?"
    );
    return <ScrollView style={ui.flex1} contentContainerStyle={ui.page}>
        {(<View style={ui.card}>
            <Text style={ui.bodyBold}>{delete_title}</Text>
            <Text style={ui.muted}>This permanently removes the conversation history from this device.</Text>
            <View style={ui.row}>
                <Button label="Cancel" kind="secondary" disabled={deleting} on_press={lambda { confirming = False; }}/>
                <Button label={"Delete all" if delete_id is None else "Delete"} kind="danger" disabled={deleting} busy={deleting} on_press={lambda { confirm_deletion(); }}/>
            </View>
        </View>) if confirming else None}
        {(<View style={[ui.card, {"gap": 2}]}>
            {[
                <View key={session.session_id} style={[ui.row, {"paddingHorizontal": 4, "borderRadius": 12, "backgroundColor": C.soft if session.session_id == active_id else C.surface}]}>
                    <Pressable
                        accessibilityRole="button"
                        accessibilityLabel={"Open chat: " + chat_title(session)}
                        accessibilityState={{"selected": session.session_id == active_id}}
                        disabled={confirming}
                        style={[ui.flex1, {"paddingVertical": 12, "paddingLeft": 8}]}
                        onPress={lambda { on_open(session.session_id); }}
                    >
                        <Text style={ui.bodyBold} numberOfLines={1}>{chat_title(session)}</Text>
                        {(<Text style={ui.muted} numberOfLines={1}>{session.messages[-1].text}</Text>) if len(session.messages) > 1 else None}
                    </Pressable>
                    <Pressable
                        accessibilityRole="button"
                        accessibilityLabel={"Delete chat: " + chat_title(session)}
                        disabled={confirming}
                        style={{"width": 44, "height": 44, "alignItems": "center", "justifyContent": "center"}}
                        onPress={lambda { ask_to_delete(session.session_id); }}
                    >
                        <AppIcon name="trash-can-outline" size={19} color={C.danger}/>
                    </Pressable>
                </View>
                for session in sessions
            ]}
        </View>) if sessions else (<Text style={ui.muted}>No saved chats yet.</Text>)}
        {(<Button label="Delete all chats" kind="secondary" disabled={confirming} icon="trash-can-outline" icon_color={C.danger} on_press={lambda { ask_to_delete(None); }}/>) if sessions else None}
    </ScrollView>;
}


def ChatConversation(
    messages: list[ChatMessage],
    sending: bool,
    clothes: list[ClothingItem],
    on_send: Callable[[str, int | None], bool],
    keyboard_height: float
) -> JsxElement {
    has draft: str = "",
        edit_index: int | None = None,
        scroll_ref: Ref[any] = Ref();

    def scroll_to_latest {
        _ = setTimeout(
            lambda {
                scroller: any = scroll_ref.current;
                if scroller { scroller.scrollToEnd({"animated": True}); }
            },
            60
        );
    }

    def start_edit(index: int, text: str) {
        if sending { return; }
        draft = text;
        edit_index = index;
        scroll_to_latest();
    }

    async def submit {
        text = draft.strip();
        if not text or sending { return; }
        if await on_send(text, edit_index) {
            draft = "";
            edit_index = None;
        }
    }

    def items_for(ids: list[str]) -> list[ClothingItem] {
        by_id = {c.clothing_item_id: c for c in clothes};
        return [by_id[i] for i in ids if i in by_id];
    }

    # Expo Go on iOS can ignore KeyboardAvoidingView when the screen is nested
    # inside our custom tab shell. Reserve the measured keyboard space directly
    # so the composer always sits immediately above the keyboard.
    keyboard_inset = keyboard_height if Platform.OS == "ios" else 0.0;

    return <View style={ui.screen}>
        <ScrollView
            ref={scroll_ref}
            style={ui.flex1}
            contentContainerStyle={ui.page}
            keyboardShouldPersistTaps="handled"
            keyboardDismissMode="interactive"
            onContentSizeChange={lambda (_width: float, _height: float) { scroll_to_latest(); }}
        >
            {(
                <View style={{"gap": 8}}>
                    <Text style={ui.muted}>Ask what to wear, how to style an item, or what fits your plans. I know your closet, the weather and your calendar.</Text>
                    <View style={ui.wrap}>
                        {[
                            <View key={s} style={[ui.chip, {"backgroundColor": "#E2D1C2", "borderWidth": 1, "borderColor": "#D2BBA8"}]}>
                                <Text style={ui.chipText} onPress={lambda { on_send(s, None); }}>{s}</Text>
                            </View>
                            for s in SUGGESTIONS
                        ]}
                    </View>
                </View>
            ) if not messages else None}
            {[
                <View key={str(n)} style={{"gap": 6}}>
                    <View style={ui.bubbleUser if m.role == "user" else ui.bubbleBot}>
                        <Text style={ui.bubbleUserText if m.role == "user" else (ui.muted if m.role == "error" else ui.body)}>{m.text}</Text>
                    </View>
                    {(
                        <Pressable style={{"alignSelf": "flex-end"}} onPress={lambda { start_edit(n, m.text); }}>
                            <Text style={ui.link}>Edit & resend</Text>
                        </Pressable>
                    ) if m.role == "user" and not sending else None}
                    {(
                        <ScrollView horizontal={True} showsHorizontalScrollIndicator={False}>
                            <View style={ui.row}>
                                {[
                                    <View key={item.clothing_item_id} style={{"width": 84, "gap": 2}}>
                                        <Image source={{"uri": resolve_clothing_image_uri(item.image_path)}} style={[ui.thumb, {"width": 84, "height": 84}]} resizeMode="cover"/>
                                        <Text style={ui.muted} numberOfLines={2}>{item.name}</Text>
                                    </View>
                                    for item in items_for(m.clothing_item_ids)
                                ]}
                            </View>
                        </ScrollView>
                    ) if m.role == "assistant" and len(m.clothing_item_ids) > 0 else None}
                    {(
                        <View style={{"gap": 4}}>
                            <Text style={ui.muted}>Shop the pieces (tap to open):</Text>
                            <ScrollView horizontal={True} showsHorizontalScrollIndicator={False}>
                                <View style={ui.row}>
                                    {[
                                        <Pressable key={p.link + p.title} style={[ui.card, {"width": 150, "padding": 8, "gap": 4}]} onPress={lambda { Linking.openURL(p.link); }}>
                                            <Image source={{"uri": p.thumbnail}} style={{"width": "100%", "height": 120, "borderRadius": 10, "backgroundColor": C.soft}} resizeMode="contain"/>
                                            <Text style={ui.body} numberOfLines={2}>{p.title}</Text>
                                            <Text style={ui.muted} numberOfLines={1}>{(p.price + " · " if p.price else "") + p.source}</Text>
                                            {(<Text style={ui.muted} numberOfLines={2}>{p.reason}</Text>) if p.reason else None}
                                        </Pressable>
                                        for p in m.shop_items
                                    ]}
                                </View>
                            </ScrollView>
                        </View>
                    ) if m.role == "assistant" and len(m.shop_items) > 0 else None}
                </View>
                for (n, m) in enumerate(messages)
            ]}
            {(
                <View style={[ui.bubbleBot, ui.row]}>
                    <ActivityIndicator size="small" color={C.accent}/>
                    <Text style={ui.muted}>Thinking...</Text>
                </View>
            ) if sending else None}
        </ScrollView>
        <View style={{"padding": 12, "gap": 8, "marginBottom": keyboard_inset, "backgroundColor": C.bg, "borderTopWidth": 1, "borderColor": C.line}}>
            {(<View style={ui.rowBetween}>
                <Text style={ui.muted}>Editing message</Text>
                <Pressable accessibilityRole="button" onPress={lambda { edit_index = None; draft = ""; }}>
                    <Text style={ui.link}>Cancel</Text>
                </Pressable>
            </View>) if edit_index is not None and not sending else None}
            <View style={ui.row}>
                <TextInput
                    style={ui.input}
                    value={draft}
                    placeholder="What should I wear today?"
                    onChangeText={lambda (t: str) { draft = t; }}
                    onFocus={lambda { scroll_to_latest(); }}
                    onSubmitEditing={lambda { submit(); }}
                    returnKeyType="send"
                    editable={not sending}
                />
                <Button label="Send" grow={False} disabled={sending or not draft.strip()} busy={sending} on_press={lambda { submit(); }}/>
            </View>
        </View>
    </View>;
}


def:pub ChatScreen(
    sessions: list[ChatSession],
    active_id: str,
    sending: bool,
    ready: bool,
    error: str,
    clothes: list[ClothingItem],
    keyboard_height: float,
    on_new: Callable[[], None],
    on_open: Callable[[str], None],
    on_delete: Callable[[str | None], bool],
    on_send: Callable[[str, str, int | None], bool],
    on_retry: Callable[[], None]
) -> JsxElement {
    has history_open: bool = False;

    def new_conversation {
        Keyboard.dismiss();
        on_new();
        history_open = False;
    }

    selected = [session for session in sessions if session.session_id == active_id];
    active = selected[0] if selected else None;
    title = "Chat history" if history_open else (chat_title(active) if active is not None else "Stylist");
    return <View style={ui.screen}>
        <View style={[ui.row, {"paddingHorizontal": 16, "paddingVertical": 10, "borderBottomWidth": 1, "borderColor": C.line}]}>
            <Pressable
                accessibilityRole="button"
                accessibilityLabel={"Back to chat" if history_open else "Chat history"}
                disabled={not ready}
                style={ui.iconButton}
                onPress={lambda { Keyboard.dismiss(); history_open = not history_open; }}
            >
                <AppIcon name={"chevron-left" if history_open else "history"} size={23}/>
            </Pressable>
            <Text accessibilityRole="header" style={[ui.textH2, ui.flex1]} numberOfLines={1}>{title}</Text>
            <Button label="New chat" icon="pencil-plus-outline" kind="secondary" grow={False} disabled={not ready} on_press={new_conversation}/>
        </View>
        {(<Text accessibilityLiveRegion="polite" style={[ui.muted, {"paddingHorizontal": 16, "paddingTop": 10}]}>{error}</Text>) if error else None}
        {(<View style={ui.page}>
            {(<Button label="Retry" kind="secondary" on_press={lambda { on_retry(); }}/>) if error else (<ActivityIndicator color={C.accent}/>)}
        </View>) if not ready else (
            <View style={ui.flex1}>
                {(<ChatHistory sessions={sessions} active_id={active_id} on_delete={on_delete} on_open={lambda (session_id: str) { on_open(session_id); history_open = False; }}/>) if history_open else None}
                <View style={[ui.flex1, {"display": "none" if history_open else "flex"}]}>
                    <ChatConversation
                        key={active_id}
                        messages={active.messages if active is not None else []}
                        sending={sending}
                        clothes={clothes}
                        keyboard_height={keyboard_height}
                        on_send={lambda (text: str, edit_index: int | None) { return on_send(active_id, text, edit_index); }}
                    />
                </View>
            </View>
        )}
    </View>;
}
