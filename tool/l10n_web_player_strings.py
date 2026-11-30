# The interface strings docker-web-player adds, in every language
# (lib/l10n/GLOSSARY.md), and the one it retires. Run once to add them to the
# ARB files:
#   python3 tool/l10n_web_player_strings.py && flutter gen-l10n
# Keys already in a file are replaced, so it can be run again.
import json
import os
import sys

LANGS = ["en", "de", "fr", "es", "pt", "it", "ja", "zh", "zh_Hant", "zh_Hant_HK", "ar"]

# key: (placeholders, {lang: text}); zh_Hant_HK falls back to zh_Hant.
S = {
    "allStreamsInUse": ({}, {
        "en": "All streams are in use",
        "de": "Alle Streams sind in Verwendung",
        "fr": "Tous les flux sont utilisés",
        "es": "Todas las emisiones están en uso",
        "pt": "Todas as transmissões estão em uso",
        "it": "Tutti i flussi sono in uso",
        "ja": "すべてのストリームが使用中です",
        "zh": "所有流都在使用中",
        "zh_Hant": "所有串流都在使用中",
    }),
    "allStreamsWatchingLive": ({}, {
        "en": "All streams are in use. Watching live.",
        "de": "Alle Streams sind in Verwendung. Du siehst live.",
        "fr": "Tous les flux sont utilisés. Lecture en direct.",
        "es": "Todas las emisiones están en uso. Viendo en directo.",
        "pt": "Todas as transmissões estão em uso. Assistindo ao vivo.",
        "it": "Tutti i flussi sono in uso. Visione in diretta.",
        "ja": "すべてのストリームが使用中です。ライブで再生しています。",
        "zh": "所有流都在使用中。正在观看直播。",
        "zh_Hant": "所有串流都在使用中。正在觀看直播。",
    }),
    "channelIsntPlaying": ({}, {
        "en": "This channel isn't playing right now",
        "de": "Dieser Sender läuft gerade nicht",
        "fr": "Cette chaîne n'est pas diffusée pour le moment",
        "es": "Este canal no se está emitiendo ahora",
        "pt": "Este canal não está passando agora",
        "it": "Questo canale non è in onda al momento",
        "ja": "このチャンネルは現在再生されていません",
        "zh": "此频道现在没有播放",
        "zh_Hant": "此頻道現在沒有播放",
    }),
    "notAvailableInBrowser": ({}, {
        "en": "Not available in the browser",
        "de": "Im Browser nicht verfügbar",
        "fr": "Non disponible dans le navigateur",
        "es": "No disponible en el navegador",
        "pt": "Indisponível no navegador",
        "it": "Non disponibile nel browser",
        "ja": "ブラウザーでは利用できません",
        "zh": "在浏览器中不可用",
        "zh_Hant": "在瀏覽器中無法使用",
    }),
    "mute": ({}, {
        "en": "Mute", "de": "Stumm", "fr": "Couper le son", "es": "Silenciar", "pt": "Silenciar",
        "it": "Disattiva audio", "ja": "ミュート", "zh": "静音", "zh_Hant": "靜音",
    }),
    "unmute": ({}, {
        "en": "Unmute", "de": "Ton an", "fr": "Rétablir le son", "es": "Activar sonido", "pt": "Ativar som",
        "it": "Riattiva audio", "ja": "ミュート解除", "zh": "取消静音", "zh_Hant": "取消靜音",
    }),
    "volume": ({}, {
        "en": "Volume", "de": "Lautstärke", "fr": "Volume", "es": "Volumen", "pt": "Volume",
        "it": "Volume", "ja": "音量", "zh": "音量", "zh_Hant": "音量",
    }),
    "channelUp": ({}, {
        "en": "Channel up", "de": "Nächster Sender", "fr": "Chaîne suivante", "es": "Canal siguiente",
        "pt": "Próximo canal", "it": "Canale successivo", "ja": "次のチャンネル", "zh": "下一个频道", "zh_Hant": "下一個頻道",
    }),
    "channelDown": ({}, {
        "en": "Channel down", "de": "Vorheriger Sender", "fr": "Chaîne précédente", "es": "Canal anterior",
        "pt": "Canal anterior", "it": "Canale precedente", "ja": "前のチャンネル", "zh": "上一个频道", "zh_Hant": "上一個頻道",
    }),
}

# Retired: the Watch page lists every channel now (noChannelsYet2 says it).
GONE = ["watchNoChannels"]


# Arabic (arabic-language): text placeholders are wrapped in directional
# isolates, U+2068 and U+2069 (lib/l10n/GLOSSARY.md).
AR = {
    "allStreamsInUse": "كل قنوات البث قيد الاستخدام",
    "allStreamsWatchingLive": "كل قنوات البث قيد الاستخدام. المشاهدة مباشرة.",
    "channelIsntPlaying": "لا تُعرض هذه القناة الآن",
    "notAvailableInBrowser": "غير متاح في المتصفح",
    "mute": "كتم الصوت",
    "unmute": "إلغاء كتم الصوت",
    "volume": "مستوى الصوت",
    "channelUp": "القناة التالية",
    "channelDown": "القناة السابقة",
}

def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib", "l10n")
    for lang in LANGS:
        path = os.path.join(root, f"app_{lang}.arb")
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        for key in GONE:
            data.pop(key, None)
            data.pop("@" + key, None)
        for key, (placeholders, texts) in S.items():
            text = texts.get(lang) or (texts.get("zh_Hant") if lang == "zh_Hant_HK" else None) or (AR.get(key) if lang == "ar" else None)
            if text is None:
                sys.exit(f"{key}: no {lang} text")
            data[key] = text
            if lang == "en" and placeholders:
                data["@" + key] = {"placeholders": {p: {"type": t} for p, t in placeholders.items()}}
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.write("\n")


if __name__ == "__main__":
    main()
