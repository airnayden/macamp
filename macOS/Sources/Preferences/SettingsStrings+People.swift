// SettingsStrings+People — the names of the settings for the listeners and the assistant.
import Foundation

extension SettingsStrings {
    static let separateListeners = LocalizedStringResource(
        "app.settings.separateListeners",
        defaultValue: "Separate listeners",
        comment: "Setting: profiles"
    )

    static let separateListenersDetail = LocalizedStringResource(
        "app.settings.separateListeners.detail",
        defaultValue: """
        Each person has their own folders, favourites, plays and playlists. These settings are shared.
        """,
        comment: "What the separate listeners setting does"
    )

    static let separateListenersWords = LocalizedStringResource(
        "app.settings.separateListeners.words",
        defaultValue: "profiles, users, accounts, family",
        comment: "Extra words the separate listeners setting is found by, separated by commas"
    )

    static let people = LocalizedStringResource(
        "app.settings.people",
        defaultValue: "People",
        comment: "Setting row: the listeners"
    )

    static let peopleDetail = LocalizedStringResource(
        "app.settings.people.detail",
        defaultValue: "Someone with a PIN has to type it before MacAMP switches to them.",
        comment: "What a PIN is for"
    )

    static let peopleOff = LocalizedStringResource(
        "app.settings.people.off",
        defaultValue: "Switch on “Separate listeners” first.",
        comment: "In place of the listeners while the setting above it is off; the quoted words are its name"
    )

    static let listeningNow = LocalizedStringResource(
        "app.settings.people.active",
        defaultValue: "Listening now",
        comment: "Under the listener who is active"
    )

    static let asksForPIN = LocalizedStringResource(
        "app.settings.people.locked",
        defaultValue: "Asks for a PIN",
        comment: "Under a listener protected with a PIN"
    )

    static let moveListener = LocalizedStringResource(
        "app.settings.moveListener",
        defaultValue: "Move a listener to another Mac",
        comment: "Setting row: export and import of a listener"
    )

    static let moveListenerDetail = LocalizedStringResource(
        "app.settings.moveListener.detail",
        defaultValue: """
        Saves the listening history of whoever is listening now to a file. PIN, folders and photo stay here.
        """,
        comment: "What the export contains"
    )

    static let moveListenerWords = LocalizedStringResource(
        "app.settings.moveListener.words",
        defaultValue: "backup, export, import, transfer, profile",
        comment: "Extra words the move setting is found by, separated by commas"
    )

    static let exportListener = LocalizedStringResource(
        "app.settings.moveListener.export",
        defaultValue: "Export…",
        comment: "Button: saves a listener to a file"
    )

    static let importListener = LocalizedStringResource(
        "app.settings.moveListener.import",
        defaultValue: "Import…",
        comment: "Button: reads a listener from a file"
    )

    static let useAssistant = LocalizedStringResource(
        "app.settings.useAssistant",
        defaultValue: "Use the assistant",
        comment: "Setting: switches the assistant on"
    )

    static let useAssistantDetail = LocalizedStringResource(
        "app.settings.useAssistant.detail",
        defaultValue: "Ask for a playlist, or about your music. Nothing it suggests is saved until you say so.",
        comment: "What the assistant does"
    )

    static let useAssistantWords = LocalizedStringResource(
        "app.settings.useAssistant.words",
        defaultValue: "AI, intelligence, chat",
        comment: "Extra words the assistant setting is found by, separated by commas"
    )

    static let whoAnswers = LocalizedStringResource(
        "app.settings.whoAnswers",
        defaultValue: "Who answers",
        comment: "Setting: the AI provider"
    )

    static let whoAnswersDetail = LocalizedStringResource(
        "app.settings.whoAnswers.detail",
        defaultValue: """
        Ollama on this Mac sends nothing out. The others get your question and the names they look up.
        """,
        comment: "What each AI provider receives"
    )

    static let whoAnswersWords = LocalizedStringResource(
        "app.settings.whoAnswers.words",
        defaultValue: "provider, model, Ollama, OpenAI, Anthropic, Google, Claude, ChatGPT, Gemini, key",
        comment: "Extra words the provider setting is found by, separated by commas"
    )

    static let abilities = LocalizedStringResource(
        "app.settings.abilities",
        defaultValue: "What it may do",
        comment: "Setting row: the parts of the assistant that can be switched off"
    )

    static let abilityMixes = LocalizedStringResource(
        "app.settings.ability.mixes",
        defaultValue: "Keep the mixes fresh",
        comment: "Assistant ability: Daily Mix and Rediscover"
    )

    static let abilityTidy = LocalizedStringResource(
        "app.settings.ability.tidy",
        defaultValue: "Tidy up playlists",
        comment: "Assistant ability: suggests better order, names and folders"
    )

    static let abilityRediscover = LocalizedStringResource(
        "app.settings.ability.rediscover",
        defaultValue: "Bring back old favourites",
        comment: "Assistant ability: finds songs not played in a while"
    )

    static let abilitySumUp = LocalizedStringResource(
        "app.settings.ability.sumUp",
        defaultValue: "Sum up my listening",
        comment: "Assistant ability: a short summary of the listening history"
    )

    static let abilityCheck = LocalizedStringResource(
        "app.settings.ability.check",
        defaultValue: "Check the library",
        comment: "Assistant ability: finds duplicates and missing details"
    )

    static let abilityDescribeDetail = LocalizedStringResource(
        "app.settings.ability.describe.detail",
        defaultValue: "You see each one before it is saved.",
        comment: "Under the assistant ability to make playlists from a description"
    )

    static let abilityMixesDetail = LocalizedStringResource(
        "app.settings.ability.mixes.detail",
        defaultValue: "Daily Mix and the mixes for the time of day.",
        comment: "Under the assistant ability to keep the mixes fresh"
    )

    static let abilityTidyDetail = LocalizedStringResource(
        "app.settings.ability.tidy.detail",
        defaultValue: "Better order, names and folders.",
        comment: "Under the assistant ability to tidy up playlists"
    )

    static let abilityRediscoverDetail = LocalizedStringResource(
        "app.settings.ability.rediscover.detail",
        defaultValue: "Songs you haven’t played in a while.",
        comment: "Under the assistant ability to bring back old favourites"
    )

    static let abilitySumUpDetail = LocalizedStringResource(
        "app.settings.ability.sumUp.detail",
        defaultValue: "A few sentences about what you play.",
        comment: "Under the assistant ability to sum up the listening history"
    )

    static let abilityCheckDetail = LocalizedStringResource(
        "app.settings.ability.check.detail",
        defaultValue: "Doubles, spellings and missing details.",
        comment: "Under the assistant ability to check the library"
    )

    static let pressPlay = LocalizedStringResource(
        "app.settings.pressPlay",
        defaultValue: "Let it press play",
        comment: "Setting: the assistant may control playback"
    )

    static let pressPlayDetail = LocalizedStringResource(
        "app.settings.pressPlay.detail",
        defaultValue: "It plays, pauses and skips when you ask it to.",
        comment: "What the assistant playback setting does"
    )

    static let webMusic = LocalizedStringResource(
        "app.settings.webMusic",
        defaultValue: "Look up music on the web",
        comment: "Setting: web suggestions"
    )

    static let webMusicDetail = LocalizedStringResource(
        "app.settings.webMusic.detail",
        defaultValue: """
        For songs you don’t have. Only artist and song names are sent. It needs a provider under “Who answers”.
        """,
        comment: "What the web setting does; the quoted words are the name of another setting"
    )

    static let webMusicKeys = LocalizedStringResource(
        "app.settings.webMusic.keys",
        defaultValue: "Your own keys…",
        comment: "Button: shows the fields for the optional API keys"
    )

    static let tempo = LocalizedStringResource(
        "app.settings.tempo",
        defaultValue: "Tempo and energy",
        comment: "Setting row: measures the songs for the assistant"
    )

    static let tempoWords = LocalizedStringResource(
        "app.settings.tempo.words",
        defaultValue: "analyze, BPM, measure",
        comment: "Extra words the tempo setting is found by, separated by commas"
    )

    static func measured(count: Int, total: Int) -> LocalizedStringResource {
        LocalizedStringResource(
            "app.settings.measured",
            defaultValue: "\(count) of \(total) songs measured.",
            comment: "How many songs have been measured; %1$lld of %2$lld"
        )
    }

    static let measureRest = LocalizedStringResource(
        "app.settings.measureRest",
        defaultValue: "Measure the rest",
        comment: "Button: measures the songs that have not been measured yet"
    )

    static let measureAgain = LocalizedStringResource(
        "app.settings.measureAgain",
        defaultValue: "Measure all again…",
        comment: "Button: throws the measurements away and starts over, after asking"
    )

    static let otherApps = LocalizedStringResource(
        "app.settings.otherApps",
        defaultValue: "Other AI apps",
        comment: "Setting row: apps on this Mac that may read the library"
    )

    static let otherAppsDetail = LocalizedStringResource(
        "app.settings.otherApps.detail",
        defaultValue: "Apps on this Mac can read your library through MacAMP. Nothing outside this Mac can.",
        comment: "What access for other apps means"
    )

    static let otherAppsWords = LocalizedStringResource(
        "app.settings.otherApps.words",
        defaultValue: "MCP, external access, server, port, Claude, ChatGPT",
        comment: "Extra words the other apps setting is found by, separated by commas"
    )

    static let setUp = LocalizedStringResource(
        "app.settings.setUp",
        defaultValue: "Set up…",
        comment: "Button: opens a sheet to set something up"
    )

    static let moreTools = LocalizedStringResource(
        "app.settings.moreTools",
        defaultValue: "More tools",
        comment: "Setting row: MCP servers the assistant may use"
    )

    static let moreToolsDetail = LocalizedStringResource(
        "app.settings.moreTools.detail",
        defaultValue: "Tool servers (MCP) the assistant may use.",
        comment: "What the tool servers are"
    )
}
