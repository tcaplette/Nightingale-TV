# The menu's interface strings (menu-reorganization), in every language
# (lib/l10n/GLOSSARY.md: Picture & sound, Servers, Other devices, System,
# Edit channels, On air). Run to add them to the ARB files:
#   python3 tool/l10n_menu_strings.py && flutter gen-l10n
# Keys already in a file are replaced, so it can be run again. English comes
# from app_en.arb; zh_Hant_HK is written from zh_Hant with the glossary's
# Hong Kong words (HK), not converted. The menu paths named in older strings
# (the shares notice, the phone remote's pairing help, Retro look's channel
# overrides) are moved to the new places in every language.
import json
import os
import sys

LANGS = ["de", "fr", "es", "pt", "it", "ja", "zh", "zh_Hant", "zh_Hant_HK", "ar"]

# Arabic: text placeholders isolated as the rest of app_ar.arb has them.
def iso(name):
    return "⁨{" + name + "}⁩"

T = {
    'menuPictureSound': {'de': 'Bild & Ton', 'fr': 'Image et son', 'es': 'Imagen y sonido', 'pt': 'Imagem e som',
                         'it': 'Immagine e audio', 'ja': '映像と音声', 'zh': '画面和声音', 'zh_Hant': '畫面和聲音',
                         'ar': 'الصورة والصوت'},
    'menuProfilesAccount': {'de': 'Profile & Konto', 'fr': 'Profils et compte', 'es': 'Perfiles y cuenta',
                            'pt': 'Perfis e conta', 'it': 'Profili e account', 'ja': 'プロフィールとアカウント',
                            'zh': '个人资料和账户', 'zh_Hant': '設定檔和帳戶', 'zh_Hant_HK': '個人檔案和帳戶',
                            'ar': 'الملفات الشخصية والحساب'},
    'menuOtherDevices': {'de': 'Andere Geräte', 'fr': 'Autres appareils', 'es': 'Otros dispositivos',
                         'pt': 'Outros dispositivos', 'it': 'Altri dispositivi', 'ja': 'ほかのデバイス',
                         'zh': '其他设备', 'zh_Hant': '其他裝置', 'ar': 'أجهزة أخرى'},
    'menuSystem': {'de': 'System', 'fr': 'Système', 'es': 'Sistema', 'pt': 'Sistema', 'it': 'Sistema',
                   'ja': 'システム', 'zh': '系统', 'zh_Hant': '系統', 'ar': 'النظام'},
    'menuOnAir': {'de': 'Auf Sendung', 'fr': "À l'antenne", 'es': 'En antena', 'pt': 'No ar', 'it': 'In onda',
                  'ja': '放送', 'zh': '播出', 'zh_Hant': '播出', 'ar': 'على الهواء'},
    'menuWhatPlays': {'de': 'Was läuft', 'fr': 'Programmation', 'es': 'Qué se emite', 'pt': 'O que passa',
                      'it': 'Cosa va in onda', 'ja': '放送する内容', 'zh': '播放内容', 'zh_Hant': '播放內容',
                      'ar': 'ما يُعرض'},
    'menuOnScreen': {'de': 'Auf dem Bildschirm', 'fr': "À l'écran", 'es': 'En pantalla', 'pt': 'Na tela',
                     'it': 'Sullo schermo', 'ja': '画面表示', 'zh': '屏幕显示', 'zh_Hant': '螢幕顯示',
                     'zh_Hant_HK': '屏幕顯示', 'ar': 'على الشاشة'},
    'menuEditChannels': {'de': 'Sender bearbeiten', 'fr': 'Modifier les chaînes', 'es': 'Editar canales',
                         'pt': 'Editar canais', 'it': 'Modifica canali', 'ja': 'チャンネルを編集', 'zh': '编辑频道',
                         'zh_Hant': '編輯頻道', 'ar': 'تعديل القنوات'},
    'menuNumberOfChannels': {'de': 'Anzahl der Sender', 'fr': 'Nombre de chaînes', 'es': 'Número de canales',
                             'pt': 'Número de canais', 'it': 'Numero di canali', 'ja': 'チャンネル数',
                             'zh': '频道数', 'zh_Hant': '頻道數', 'ar': 'عدد القنوات'},
    'menuGuideRange': {'de': 'Guide-Zeitraum', 'fr': 'Portée du guide', 'es': 'Alcance de la guía',
                       'pt': 'Alcance do guia', 'it': 'Intervallo guida', 'ja': '番組表の範囲', 'zh': '节目指南范围',
                       'zh_Hant': '節目表範圍', 'ar': 'مدى الدليل'},
    'menuOrder': {'de': 'Reihenfolge', 'fr': 'Ordre', 'es': 'Orden', 'pt': 'Ordem', 'it': 'Ordine',
                  'ja': '再生順', 'zh': '播放顺序', 'zh_Hant': '播放順序', 'ar': 'الترتيب'},
    'menuUseDefaultCard': {'de': 'Standardkarte verwenden', 'fr': 'Utiliser la carte par défaut',
                           'es': 'Usar la tarjeta predeterminada', 'pt': 'Usar o cartão padrão',
                           'it': 'Usa la scheda predefinita', 'ja': '標準のカードを使う', 'zh': '使用默认卡片',
                           'zh_Hant': '使用預設卡片', 'ar': 'استخدام البطاقة الافتراضية'},
    'menuYourImage': {'de': 'Dein Bild', 'fr': 'Votre image', 'es': 'Tu imagen', 'pt': 'Sua imagem',
                      'it': 'La tua immagine', 'ja': '選んだ画像', 'zh': '你的图片', 'zh_Hant': '你的圖片',
                      'ar': 'صورتك'},
    'menuReshuffleNow': {'de': 'Jetzt neu mischen', 'fr': 'Remélanger maintenant', 'es': 'Volver a mezclar ahora',
                         'pt': 'Embaralhar de novo agora', 'it': 'Rimescola ora', 'ja': '今すぐシャッフルし直す',
                         'zh': '立即重新随机排列', 'zh_Hant': '立即重新隨機排列', 'ar': 'إعادة الخلط الآن'},
    'menuContent': {'de': 'Inhalt', 'fr': 'Contenu', 'es': 'Contenido', 'pt': 'Conteúdo', 'it': 'Contenuto',
                    'ja': '内容', 'zh': '内容', 'zh_Hant': '內容', 'ar': 'المحتوى'},
    'menuMainSettingOnly': {'de': 'Haupteinstellung', 'fr': 'Réglage principal', 'es': 'Ajuste principal',
                            'pt': 'Configuração principal', 'it': 'Impostazione principale', 'ja': '全体の設定',
                            'zh': '主设置', 'zh_Hant': '主要設定', 'ar': 'الإعداد الرئيسي'},
    'menuSetForChannel': {'de': 'Für diesen Sender eingestellt', 'fr': 'Réglé pour cette chaîne',
                          'es': 'Ajustado para este canal', 'pt': 'Definido para este canal',
                          'it': 'Impostato per questo canale', 'ja': 'このチャンネル専用', 'zh': '本频道单独设置',
                          'zh_Hant': '本頻道單獨設定', 'ar': 'مضبوط لهذه القناة'},
    'menuChannelCount': {'de': '{count, plural, =1{1 Sender} other{{count} Sender}}',
                         'fr': '{count, plural, =1{1 chaîne} other{{count} chaînes}}',
                         'es': '{count, plural, =1{1 canal} other{{count} canales}}',
                         'pt': '{count, plural, =1{1 canal} other{{count} canais}}',
                         'it': '{count, plural, =1{1 canale} other{{count} canali}}',
                         'ja': '{count, plural, other{{count} チャンネル}}',
                         'zh': '{count, plural, other{{count} 个频道}}',
                         'zh_Hant': '{count, plural, other{{count} 個頻道}}',
                         'ar': '{count, plural, zero{لا قنوات} one{قناة واحدة} two{قناتان} few{{count} قنوات} '
                               'many{{count} قناة} other{{count} قناة}}'},
    'menuSleepLeft': {'de': 'Noch {minutes} Min.', 'fr': 'Encore {minutes} min', 'es': 'Quedan {minutes} min',
                      'pt': 'Faltam {minutes} min', 'it': 'Ancora {minutes} min', 'ja': '残り {minutes} 分',
                      'zh': '还剩 {minutes} 分钟', 'zh_Hant': '還剩 {minutes} 分鐘',
                      'ar': 'متبقٍ ' + iso('minutes') + ' د'},
    'menuNumberTitle': {'de': 'Sendernummer', 'fr': 'Numéro de chaîne', 'es': 'Número de canal',
                        'pt': 'Número do canal', 'it': 'Numero del canale', 'ja': 'チャンネル番号',
                        'zh': '频道号', 'zh_Hant': '頻道號碼', 'ar': 'رقم القناة'},
    'menuNumberSwap': {'de': 'Hat ein anderer Sender diese Nummer, tauschen die beiden.',
                       'fr': "Si une autre chaîne a ce numéro, les deux s'échangent.",
                       'es': 'Si otro canal tiene este número, los dos se intercambian.',
                       'pt': 'Se outro canal tiver este número, os dois trocam.',
                       'it': 'Se un altro canale ha questo numero, i due si scambiano.',
                       'ja': 'ほかのチャンネルがこの番号を使っている場合は、2 つの番号を入れ替えます。',
                       'zh': '如果另一个频道已使用这个号码，两者会互换。',
                       'zh_Hant': '如果另一個頻道已使用這個號碼，兩者會互換。',
                       'ar': 'إذا كان لقناة أخرى هذا الرقم، تتبادل القناتان رقميهما.'},
    'menuNumberTooLow': {'de': 'Die Nummer muss 1 oder größer sein.', 'fr': 'Le numéro doit être 1 ou plus.',
                         'es': 'El número debe ser 1 o más.', 'pt': 'O número deve ser 1 ou mais.',
                         'it': 'Il numero deve essere 1 o più.', 'ja': '番号は 1 以上にしてください。',
                         'zh': '号码必须为 1 或以上。', 'zh_Hant': '號碼必須為 1 或以上。',
                         'ar': 'يجب أن يكون الرقم 1 أو أكثر.'},
    'menuVersion': {'de': 'Version {version}', 'fr': 'Version {version}', 'es': 'Versión {version}',
                    'pt': 'Versão {version}', 'it': 'Versione {version}', 'ja': 'バージョン {version}',
                    'zh': '版本 {version}', 'zh_Hant': '版本 {version}', 'ar': 'الإصدار ' + iso('version')},
    'menuAboutChannels': {'de': 'Deine Senderliste, der TV-Guide und was auf deinen Sendern läuft.',
                          'fr': 'Votre grille, le guide et ce qui passe sur vos chaînes.',
                          'es': 'Tu parrilla, la guía y lo que se emite en tus canales.',
                          'pt': 'Sua grade, o guia e o que passa nos seus canais.',
                          'it': 'Il tuo palinsesto, la guida e cosa va in onda sui tuoi canali.',
                          'ja': 'チャンネル構成、番組表、各チャンネルで放送する内容。',
                          'zh': '你的频道列表、节目指南，以及频道上播出的内容。',
                          'zh_Hant': '你的頻道列表、節目表，以及頻道上播出的內容。',
                          'ar': 'قائمة قنواتك ودليل البرامج وما يُعرض على قنواتك.'},
    'menuAboutPictureSound': {'de': 'Wie Sendungen laufen und aussehen: Qualität, Untertitel, Ton und der Retro-Look.',
                              'fr': "Comment les programmes s'affichent : qualité, sous-titres, son et look rétro.",
                              'es': 'Cómo se ven y se oyen los programas: calidad, subtítulos, sonido y el aspecto retro.',
                              'pt': 'Como os programas tocam e aparecem: qualidade, legendas, som e o visual retrô.',
                              'it': 'Come si vedono e si sentono i programmi: qualità, sottotitoli, audio e stile retrò.',
                              'ja': '番組の再生と見た目：画質、字幕、音声、レトロな見た目。',
                              'zh': '节目的播放和外观：画质、字幕、声音和复古外观。',
                              'zh_Hant': '節目的播放和外觀：畫質、字幕、聲音和復古外觀。',
                              'ar': 'طريقة تشغيل البرامج ومظهرها: الجودة والترجمة والصوت والمظهر القديم.'},
    'menuAboutServers': {'de': 'Woher die Sendungen kommen: deine Medienserver, Live-TV-Quellen und die Mediathek.',
                         'fr': 'La provenance des programmes : vos serveurs multimédias, les sources de TV en direct et la bibliothèque.',
                         'es': 'De dónde vienen los programas: tus servidores multimedia, las fuentes de TV en directo y la biblioteca.',
                         'pt': 'De onde vêm os programas: seus servidores de mídia, as fontes de TV ao vivo e a biblioteca.',
                         'it': 'Da dove arrivano i programmi: i tuoi server multimediali, le sorgenti di TV in diretta e la libreria.',
                         'ja': '番組の取得元：メディアサーバー、ライブ TV のソース、ライブラリ。',
                         'zh': '节目的来源：你的媒体服务器、直播电视来源和媒体库。',
                         'zh_Hant': '節目的來源：你的媒體伺服器、直播電視來源和媒體庫。',
                         'ar': 'مصدر البرامج: خوادم الوسائط لديك ومصادر البث المباشر والمكتبة.'},
    'menuAboutProfilesAccount': {'de': 'Wer zuschaut, das Konto des Haushalts, Teilen und der Verlauf.',
                                 'fr': "Qui regarde, le compte du foyer, le partage et l'historique.",
                                 'es': 'Quién está viendo, la cuenta del hogar, compartir y el historial.',
                                 'pt': 'Quem está assistindo, a conta da casa, o compartilhamento e o histórico.',
                                 'it': "Chi guarda, l'account della casa, la condivisione e la cronologia.",
                                 'ja': '視聴中のプロフィール、世帯のアカウント、共有、履歴。',
                                 'zh': '正在观看的人、家庭账户、分享和历史记录。',
                                 'zh_Hant': '正在觀看的人、家庭帳戶、分享和記錄。',
                                 'ar': 'من يشاهد، وحساب المنزل، والمشاركة، وسجل المشاهدة.'},
    'menuAboutOtherDevices': {'de': 'Nutze dein Handy als Fernbedienung und sende deine Sender an andere Fernseher.',
                              'fr': "Utilisez votre téléphone comme télécommande et envoyez vos chaînes vers d'autres TV.",
                              'es': 'Usa tu teléfono como mando y envía tus canales a otras TV.',
                              'pt': 'Use o celular como controle e envie seus canais para outras TVs.',
                              'it': 'Usa il telefono come telecomando e invia i tuoi canali ad altre TV.',
                              'ja': 'スマホをリモコンとして使い、チャンネルをほかの TV に送ります。',
                              'zh': '把手机用作遥控器，并把你的频道发送到其他电视。',
                              'zh_Hant': '把手機當作遙控器，並把你的頻道傳送到其他電視。',
                              'ar': 'استخدم هاتفك كجهاز تحكم، وأرسل قنواتك إلى أجهزة تلفزيون أخرى.'},
    'menuAboutSystem': {'de': 'Sprache, Sicherungen, Fehlerberichte und Lizenzen.',
                        'fr': "Langue, sauvegardes, rapports d'erreurs et licences.",
                        'es': 'Idioma, copias de seguridad, informes de errores y licencias.',
                        'pt': 'Idioma, backups, relatórios de erros e licenças.',
                        'it': 'Lingua, backup, segnalazioni di errori e licenze.',
                        'ja': '言語、バックアップ、エラーレポート、ライセンス。',
                        'zh': '语言、备份、错误报告和许可证。',
                        'zh_Hant': '語言、備份、錯誤報告和授權。',
                        'ar': 'اللغة والنسخ الاحتياطية وتقارير الأخطاء والتراخيص.'},
    'menuAddYouTube': {'de': 'YouTube hinzufügen', 'fr': 'Ajouter YouTube', 'es': 'Añadir YouTube',
                       'pt': 'Adicionar YouTube', 'it': 'Aggiungi YouTube', 'ja': 'YouTube を追加',
                       'zh': '添加 YouTube', 'zh_Hant': '新增 YouTube', 'ar': 'إضافة YouTube'},
    'colorDefault': {'de': 'Standard', 'fr': 'Par défaut', 'es': 'Predeterminado', 'pt': 'Padrão',
                     'it': 'Predefinito', 'ja': 'デフォルト', 'zh': '默认', 'zh_Hant': '預設', 'ar': 'افتراضي'},
}

# The menu paths in older strings: (old, new) per language, applied to each
# key. Already-moved text is left alone, so the script can be run again.
PATHS = {
    'sharing': ('sharingNewShares', 'sharingNewSharesMany'),
    'phone': ('openMenuPhone', 'remotePairHelp'),
    'overrides': ('channelOverrides',),
}
MOVES = {
    'de': {'sharing': [('Menü → Teilen', 'Menü → Profile & Konto → Teilen')],
           'phone': [('Menü → Handy-Fernbedienung', 'Menü → Andere Geräte → Handy-Fernbedienung')],
           'overrides': [('(Sender und Symbole)', '(Sender bearbeiten)')]},
    'fr': {'sharing': [('Menu → Partage', 'Menu → Profils et compte → Partage')],
           'phone': [('Menu → Télécommande', 'Menu → Autres appareils → Télécommande')],
           'overrides': [('(Chaînes et icônes)', '(Modifier les chaînes)')]},
    'es': {'sharing': [('Menú → Compartir', 'Menú → Perfiles y cuenta → Compartir')],
           'phone': [('Menú → Mando del teléfono', 'Menú → Otros dispositivos → Mando del teléfono')],
           'overrides': [('(Canales e iconos)', '(Editar canales)')]},
    'pt': {'sharing': [('Menu → Compartilhamento', 'Menu → Perfis e conta → Compartilhamento')],
           'phone': [('Menu → Controle pelo celular', 'Menu → Outros dispositivos → Controle pelo celular')],
           'overrides': [('(Canais e ícones)', '(Editar canais)')]},
    'it': {'sharing': [('Menu → Condivisione', 'Menu → Profili e account → Condivisione')],
           'phone': [('Menu → Telecomando sul telefono', 'Menu → Altri dispositivi → Telecomando sul telefono')],
           'overrides': [('(Canali e icone)', '(Modifica canali)')]},
    'ja': {'sharing': [('［メニュー］→［共有］', '［メニュー］→［プロフィールとアカウント］→［共有］')],
           'phone': [('［メニュー］→［スマホリモコン］', '［メニュー］→［ほかのデバイス］→［スマホリモコン］'),
                     ('メニュー → スマホリモコン', 'メニュー → ほかのデバイス → スマホリモコン')],
           'overrides': [('（チャンネルとアイコン）', '（チャンネルを編集）')]},
    'zh': {'sharing': [('“菜单”→“分享”', '“菜单”→“个人资料和账户”→“分享”')],
           'phone': [('“菜单”→“手机遥控器”', '“菜单”→“其他设备”→“手机遥控器”'),
                     ('菜单 → 手机遥控器', '菜单 → 其他设备 → 手机遥控器')],
           'overrides': [('（频道和图标）', '（编辑频道）')]},
    'zh_Hant': {'sharing': [('「選單」→「分享」', '「選單」→「設定檔和帳戶」→「分享」')],
                'phone': [('「選單」→「手機遙控器」', '「選單」→「其他裝置」→「手機遙控器」'),
                          ('選單 → 手機遙控器', '選單 → 其他裝置 → 手機遙控器')],
                'overrides': [('（頻道和圖示）', '（編輯頻道）')]},
    'zh_Hant_HK': {'sharing': [('「選單」→「分享」', '「選單」→「個人檔案和帳戶」→「分享」')],
                   'phone': [('「選單」→「手機遙控器」', '「選單」→「其他裝置」→「手機遙控器」'),
                             ('選單 → 手機遙控器', '選單 → 其他裝置 → 手機遙控器')],
                   'overrides': [('（頻道和圖示）', '（編輯頻道）')]},
    'ar': {'sharing': [('القائمة › المشاركة', 'القائمة › الملفات الشخصية والحساب › المشاركة')],
           'phone': [('القائمة › جهاز التحكم بالهاتف', 'القائمة › أجهزة أخرى › جهاز التحكم بالهاتف')],
           'overrides': [('(القنوات والأيقونات)', '(تعديل القنوات)')]},
}


def main():
    root = os.path.join(os.path.dirname(__file__), "..", "lib", "l10n")
    en = json.load(open(os.path.join(root, "app_en.arb"), encoding="utf-8"))
    missing = [k for k in T if k not in en]
    untranslated = [k for k in en if k.startswith("menu") and k[4:5].isupper() and k not in T]
    if missing or untranslated:
        sys.exit(f"not in app_en.arb: {missing}; not translated here: {untranslated}")
    for lang in LANGS:
        path = os.path.join(root, f"app_{lang}.arb")
        data = json.load(open(path, encoding="utf-8"))
        for key, texts in T.items():
            text = texts.get(lang) or (texts.get("zh_Hant") if lang == "zh_Hant_HK" else None)
            if text is None:
                sys.exit(f"{key} has no {lang}")
            data[key] = text
        for group, keys in PATHS.items():
            for key in keys:
                text = data[key]
                for old, new in MOVES[lang][group]:
                    if new not in text:
                        text = text.replace(old, new)
                if not any(new in text for _, new in MOVES[lang][group]):
                    sys.exit(f"{lang} {key}: no menu path to move in {text!r}")
                data[key] = text
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.write("\n")
    print(f"{len(T)} strings and {sum(len(k) for k in PATHS.values())} paths in {len(LANGS)} languages")


if __name__ == "__main__":
    sys.exit(main())
