# The interface strings household-sync adds, in every language
# (lib/l10n/GLOSSARY.md: Household sync, Backend, Device, Publishable key).
# Run to add them to the ARB files:
#   python3 tool/l10n_household_sync_strings.py && flutter gen-l10n
# Keys already in a file are replaced, so it can be run again. English comes
# from app_en.arb; zh_Hant_HK is written from zh_Hant with the glossary's
# Hong Kong words (HK), not converted.
import json
import os
import sys

LANGS = ["de", "fr", "es", "pt", "it", "ja", "zh", "zh_Hant", "zh_Hant_HK", "ar"]

# Arabic: placeholders isolated as the rest of app_ar.arb has them.
def iso(name):
    return "⁨{" + name + "}⁩"

T = {
    "undoJoiningTheHousehold": {
        "de": "Beitritt zum Haushalt rückgängig machen", "fr": "Annuler l'adhésion au foyer",
        "es": "Deshacer la unión al hogar", "pt": "Desfazer a entrada na casa", "it": "Annulla l'adesione alla casa",
        "ja": "世帯への参加を元に戻す", "zh": "撤销加入家庭", "zh_Hant": "復原加入家庭",
        "ar": "التراجع عن الانضمام إلى المنزل",
    },
    "undoChangesFrom": {
        "de": "Änderungen von {device} rückgängig machen", "fr": "Annuler les changements de {device}",
        "es": "Deshacer los cambios de {device}", "pt": "Desfazer as alterações de {device}",
        "it": "Annulla le modifiche di {device}", "ja": "{device} での変更を元に戻す", "zh": "撤销来自 {device} 的更改",
        "zh_Hant": "復原來自 {device} 的變更", "ar": "التراجع عن تغييرات " + iso("device"),
    },
    "householdSync": {
        "de": "Haushalts-Sync", "fr": "Synchronisation du foyer", "es": "Sincronización del hogar",
        "pt": "Sincronização da casa", "it": "Sincronizzazione della casa", "ja": "世帯の同期", "zh": "家庭同步",
        "zh_Hant": "家庭同步", "ar": "مزامنة المنزل",
    },
    "householdSyncSignInTo": {
        "de": "Bei Haushalts-Sync anmelden", "fr": "Se connecter à la synchronisation du foyer",
        "es": "Iniciar sesión en Sincronización del hogar", "pt": "Entrar na Sincronização da casa",
        "it": "Accedi a Sincronizzazione della casa", "ja": "世帯の同期にサインイン", "zh": "登录家庭同步",
        "zh_Hant": "登入家庭同步", "ar": "تسجيل الدخول إلى مزامنة المنزل",
    },
    "householdSyncIntroTitle": {
        "de": "Alle Fernseher auf demselben Stand", "fr": "Tous les téléviseurs à l'unisson",
        "es": "Todos los televisores al día", "pt": "Todas as TVs em sintonia", "it": "Tutti i televisori allineati",
        "ja": "すべてのテレビを同じ状態に", "zh": "让每台电视保持一致", "zh_Hant": "讓每台電視保持一致",
        "ar": "اجعل كل أجهزة التلفزيون متطابقة",
    },
    "householdSyncIntroWhat": {
        "de": "Melde dich einmal an, und die Profile, Sender, Einstellungen und Weiterschauen dieses Haushalts bleiben auf jedem angemeldeten Fernseher, Handy und Computer gleich.",
        "fr": "Connectez-vous une fois : les profils, chaînes, réglages et Reprendre la lecture de ce foyer restent les mêmes sur chaque téléviseur, téléphone et ordinateur connecté.",
        "es": "Inicia sesión una vez y los perfiles, canales, ajustes y Seguir viendo de este hogar serán los mismos en cada televisor, teléfono y ordenador conectado.",
        "pt": "Entre uma vez e os perfis, canais, configurações e Continuar assistindo desta casa ficam iguais em cada TV, celular e computador conectado.",
        "it": "Accedi una volta e profili, canali, impostazioni e Continua a guardare di questa casa restano uguali su ogni televisore, telefono e computer collegato.",
        "ja": "一度サインインすると、この世帯のプロフィール、チャンネル、設定、続きを見るが、サインインしたすべてのテレビ、スマートフォン、パソコンで同じになります。",
        "zh": "登录一次，这个家庭的个人资料、频道、设置和继续观看就会在每台已登录的电视、手机和电脑上保持一致。",
        "zh_Hant": "登入一次，這個家庭的設定檔、頻道、設定和繼續觀看就會在每台已登入的電視、手機和電腦上保持一致。",
        "zh_Hant_HK": "登入一次，這個家庭的個人檔案、頻道、設定和繼續觀看就會在每部已登入的電視、手機和電腦上保持一致。",
        "ar": "سجّل الدخول مرة واحدة، وتبقى الملفات الشخصية والقنوات والإعدادات ومتابعة المشاهدة لهذا المنزل متطابقة على كل تلفزيون وهاتف وكمبيوتر مسجّل الدخول.",
    },
    "householdSyncIntroStored": {
        "de": "Gespeichert bei {backend}: deine E-Mail sowie Einrichtung und Wiedergabestand dieses Haushalts.",
        "fr": "Stocké sur {backend} : votre e-mail, ainsi que la configuration et l'état de visionnage de ce foyer.",
        "es": "Se guarda en {backend}: tu correo, y la configuración y el estado de reproducción de este hogar.",
        "pt": "Armazenado em {backend}: seu e-mail e a configuração e o progresso de reprodução desta casa.",
        "it": "Salvato su {backend}: la tua email, e la configurazione e lo stato di visione di questa casa.",
        "ja": "{backend} に保存されるもの：メールアドレス、この世帯の設定と視聴状況。",
        "zh": "存储在 {backend}：你的邮箱，以及这个家庭的设置和观看进度。",
        "zh_Hant": "儲存在 {backend}：你的電子郵件，以及這個家庭的設定和觀看進度。",
        "ar": "يُحفظ على " + iso("backend") + ": بريدك الإلكتروني، وإعداد هذا المنزل وحالة المشاهدة.",
    },
    "householdSyncIntroNever": {
        "de": "Kein Video, kein Passwort und keine Server-Anmeldung wird je gespeichert. Jedes Gerät meldet sich selbst bei deinen Servern an.",
        "fr": "Aucune vidéo, aucun mot de passe ni aucune connexion à un serveur n'est jamais stocké. Chaque appareil se connecte lui-même à vos serveurs.",
        "es": "Nunca se guarda ningún vídeo, contraseña ni inicio de sesión de servidor. Cada dispositivo inicia sesión en tus servidores por sí mismo.",
        "pt": "Nenhum vídeo, senha ou login de servidor é armazenado. Cada dispositivo entra nos seus servidores por conta própria.",
        "it": "Nessun video, password o accesso ai server viene mai salvato. Ogni dispositivo accede da sé ai tuoi server.",
        "ja": "動画、パスワード、サーバーへのサインイン情報は一切保存されません。各デバイスがそれぞれサーバーにサインインします。",
        "zh": "绝不存储视频、密码或服务器登录信息。每台设备自己登录你的服务器。",
        "zh_Hant": "絕不儲存影片、密碼或伺服器登入資訊。每台裝置自行登入你的伺服器。",
        "zh_Hant_HK": "絕不儲存影片、密碼或伺服器登入資訊。每部裝置自行登入你的伺服器。",
        "ar": "لا يُحفظ أي فيديو أو كلمة مرور أو تسجيل دخول إلى خادم أبدًا. يسجّل كل جهاز الدخول إلى خوادمك بنفسه.",
    },
    "householdSyncOptOut": {
        "de": "Ohne Anmeldung bleibt alles auf diesem Gerät, so wie jetzt.",
        "fr": "Sans connexion, tout reste sur cet appareil, comme maintenant.",
        "es": "Si no inicias sesión, todo se queda en este dispositivo, como ahora.",
        "pt": "Sem entrar, tudo fica neste dispositivo, como agora.",
        "it": "Senza accedere, tutto resta su questo dispositivo, come ora.",
        "ja": "サインインしなければ、これまでどおりすべてこのデバイスに残ります。",
        "zh": "不登录的话，一切都像现在一样留在这台设备上。", "zh_Hant": "不登入的話，一切都像現在一樣留在這台裝置上。",
        "zh_Hant_HK": "不登入的話，一切都像現在一樣留在這部裝置上。",
        "ar": "عدم تسجيل الدخول يُبقي كل شيء على هذا الجهاز كما هو الآن.",
    },
    "householdSyncOfficialBackend": {
        "de": "Backend von Nightingale TV", "fr": "Back-end de Nightingale TV", "es": "Backend de Nightingale TV",
        "pt": "Backend do Nightingale TV", "it": "Backend di Nightingale TV", "ja": "Nightingale TV のバックエンド",
        "zh": "Nightingale TV 的后端", "zh_Hant": "Nightingale TV 的後端", "ar": "الخادم الخلفي لـ Nightingale TV",
    },
    "householdSyncBackend": {
        "de": "Backend", "fr": "Back-end", "es": "Backend", "pt": "Backend", "it": "Backend", "ja": "バックエンド",
        "zh": "后端", "zh_Hant": "後端", "ar": "الخادم الخلفي",
    },
    "householdSyncBackendIs": {
        "de": "Backend: {name}", "fr": "Back-end : {name}", "es": "Backend: {name}", "pt": "Backend: {name}",
        "it": "Backend: {name}", "ja": "バックエンド：{name}", "zh": "后端：{name}", "zh_Hant": "後端：{name}",
        "ar": "الخادم الخلفي: " + iso("name"),
    },
    "householdSyncUseOwnBackend": {
        "de": "Eigenes Backend verwenden", "fr": "Utiliser mon propre back-end", "es": "Usar mi propio backend",
        "pt": "Usar meu próprio backend", "it": "Usa il mio backend", "ja": "自分のバックエンドを使う",
        "zh": "使用我自己的后端", "zh_Hant": "使用我自己的後端", "ar": "استخدام خادمي الخلفي",
    },
    "householdSyncUseBuild": {
        "de": "{name} verwenden", "fr": "Utiliser {name}", "es": "Usar {name}", "pt": "Usar {name}", "it": "Usa {name}",
        "ja": "{name} を使う", "zh": "使用 {name}", "zh_Hant": "使用 {name}", "ar": "استخدام " + iso("name"),
    },
    "householdSyncNoBackend": {
        "de": "Diese Version hat kein Backend für Haushalts-Sync. Verwende dein eigenes Supabase-Projekt: SELF_HOSTING.md erklärt, wie man eins einrichtet.",
        "fr": "Cette version n'a pas de back-end pour la synchronisation du foyer. Utilisez votre propre projet Supabase : SELF_HOSTING.md explique comment en créer un.",
        "es": "Esta versión no tiene backend para Sincronización del hogar. Usa tu propio proyecto de Supabase: SELF_HOSTING.md explica cómo crear uno.",
        "pt": "Esta versão não tem backend para a Sincronização da casa. Use seu próprio projeto Supabase: o SELF_HOSTING.md explica como criar um.",
        "it": "Questa versione non ha un backend per Sincronizzazione della casa. Usa il tuo progetto Supabase: SELF_HOSTING.md spiega come crearne uno.",
        "ja": "このビルドには世帯の同期用のバックエンドがありません。自分の Supabase プロジェクトを使ってください。作り方は SELF_HOSTING.md にあります。",
        "zh": "此版本没有家庭同步的后端。请使用你自己的 Supabase 项目：SELF_HOSTING.md 说明了如何创建。",
        "zh_Hant": "此版本沒有家庭同步的後端。請使用你自己的 Supabase 專案：SELF_HOSTING.md 說明了如何建立。",
        "ar": "لا يحتوي هذا الإصدار على خادم خلفي لمزامنة المنزل. استخدم مشروع Supabase الخاص بك: يشرح SELF_HOSTING.md طريقة إعداده.",
    },
    "householdSyncOwnBackendIntro": {
        "de": "Gib die Adresse deines Supabase-Projekts und seinen Publishable Key ein.",
        "fr": "Saisissez l'adresse de votre projet Supabase et sa clé publique (publishable key).",
        "es": "Escribe la dirección de tu proyecto de Supabase y su clave pública (publishable key).",
        "pt": "Digite o endereço do seu projeto Supabase e a chave pública (publishable key).",
        "it": "Inserisci l'indirizzo del tuo progetto Supabase e la sua chiave pubblica (publishable key).",
        "ja": "Supabase プロジェクトのアドレスと公開キー（publishable key）を入力してください。",
        "zh": "输入你的 Supabase 项目地址和它的公开密钥（publishable key）。",
        "zh_Hant": "輸入你的 Supabase 專案位址和它的公開金鑰（publishable key）。",
        "zh_Hant_HK": "輸入你的 Supabase 專案地址和它的公開金鑰（publishable key）。",
        "ar": "أدخل عنوان مشروع Supabase الخاص بك ومفتاحه العام (publishable key).",
    },
    "householdSyncBackendTitle": {
        "de": "Backend für Haushalts-Sync", "fr": "Back-end de la synchronisation du foyer",
        "es": "Backend de Sincronización del hogar", "pt": "Backend da Sincronização da casa",
        "it": "Backend di Sincronizzazione della casa", "ja": "世帯の同期のバックエンド", "zh": "家庭同步后端",
        "zh_Hant": "家庭同步後端", "ar": "الخادم الخلفي لمزامنة المنزل",
    },
    "householdSyncBackendPageIntro": {
        "de": "Füge die Adresse und den Publishable Key deines Supabase-Projekts ein. Dein Fernseher prüft beides, bevor er es speichert.",
        "fr": "Collez l'adresse et la clé publique de votre projet Supabase. Votre téléviseur les vérifie avant de les garder.",
        "es": "Pega la dirección y la clave pública de tu proyecto de Supabase. Tu televisor las comprueba antes de guardarlas.",
        "pt": "Cole o endereço e a chave pública do seu projeto Supabase. Sua TV confere antes de guardar.",
        "it": "Incolla l'indirizzo e la chiave pubblica del tuo progetto Supabase. Il televisore li verifica prima di salvarli.",
        "ja": "Supabase プロジェクトのアドレスと公開キーを貼り付けてください。テレビが確認してから保存します。",
        "zh": "粘贴你的 Supabase 项目地址和公开密钥。电视会先检查再保存。",
        "zh_Hant": "貼上你的 Supabase 專案位址和公開金鑰。電視會先檢查再儲存。",
        "zh_Hant_HK": "貼上你的 Supabase 專案地址和公開金鑰。電視會先檢查再儲存。",
        "ar": "الصق عنوان مشروع Supabase ومفتاحه العام. يتحقق التلفزيون منهما قبل حفظهما.",
    },
    "householdSyncBackendAddress": {
        "de": "Projektadresse", "fr": "Adresse du projet", "es": "Dirección del proyecto", "pt": "Endereço do projeto",
        "it": "Indirizzo del progetto", "ja": "プロジェクトのアドレス", "zh": "项目地址", "zh_Hant": "專案位址",
        "zh_Hant_HK": "專案地址", "ar": "عنوان المشروع",
    },
    "householdSyncBackendKey": {
        "de": "Publishable Key", "fr": "Clé publique (publishable key)", "es": "Clave pública (publishable key)",
        "pt": "Chave pública (publishable key)", "it": "Chiave pubblica (publishable key)", "ja": "公開キー（publishable key）",
        "zh": "公开密钥（publishable key）", "zh_Hant": "公開金鑰（publishable key）", "ar": "المفتاح العام (publishable key)",
    },
    "householdSyncBackendSend": {
        "de": "An den Fernseher senden", "fr": "Envoyer au téléviseur", "es": "Enviar al televisor", "pt": "Enviar para a TV",
        "it": "Invia al televisore", "ja": "テレビに送信", "zh": "发送到电视", "zh_Hant": "傳送到電視", "ar": "إرسال إلى التلفزيون",
    },
    "householdSyncBackendMissing": {
        "de": "Gib die Adresse und den Schlüssel ein.", "fr": "Remplissez l'adresse et la clé.",
        "es": "Rellena la dirección y la clave.", "pt": "Preencha o endereço e a chave.", "it": "Inserisci indirizzo e chiave.",
        "ja": "アドレスとキーの両方を入力してください。", "zh": "请填写地址和密钥。", "zh_Hant": "請填寫位址和金鑰。",
        "zh_Hant_HK": "請填寫地址和金鑰。", "ar": "املأ العنوان والمفتاح كليهما.",
    },
    "householdSyncCheckTv": {
        "de": "Schau auf deinen Fernseher, um fertig zu werden", "fr": "Terminez sur votre téléviseur",
        "es": "Termina en tu televisor", "pt": "Confira na sua TV para terminar", "it": "Completa sul televisore",
        "ja": "テレビで確認して完了してください", "zh": "请在电视上完成", "zh_Hant": "請在電視上完成", "ar": "أكمل من التلفزيون",
    },
    "householdSyncCheckBackend": {
        "de": "Prüfen und verwenden", "fr": "Vérifier et utiliser", "es": "Comprobar y usar", "pt": "Verificar e usar",
        "it": "Verifica e usa", "ja": "確認して使う", "zh": "检查并使用", "zh_Hant": "檢查並使用", "ar": "التحقق والاستخدام",
    },
    "householdSyncChecking": {
        "de": "Wird geprüft…", "fr": "Vérification…", "es": "Comprobando…", "pt": "Verificando…", "it": "Verifica in corso…",
        "ja": "確認しています…", "zh": "正在检查…", "zh_Hant": "正在檢查…", "ar": "جارٍ التحقق…",
    },
    "householdSyncSecretKey": {
        "de": "Verwende den Publishable Key, niemals den Secret Key.",
        "fr": "Utilisez la clé publique (publishable key), jamais la clé secrète (secret key).",
        "es": "Usa la clave pública (publishable key), nunca la clave secreta (secret key).",
        "pt": "Use a chave pública (publishable key), nunca a chave secreta (secret key).",
        "it": "Usa la chiave pubblica (publishable key), mai la chiave segreta (secret key).",
        "ja": "公開キー（publishable key）を使ってください。シークレットキー（secret key）は使わないでください。",
        "zh": "请使用公开密钥（publishable key），切勿使用私密密钥（secret key）。",
        "zh_Hant": "請使用公開金鑰（publishable key），切勿使用私密金鑰（secret key）。",
        "ar": "استخدم المفتاح العام (publishable key)، وليس المفتاح السري (secret key) أبدًا.",
    },
    "householdSyncNotSetUp": {
        "de": "Dieses Backend ist nicht für Haushalts-Sync eingerichtet. SELF_HOSTING.md erklärt, wie.",
        "fr": "Ce back-end n'est pas configuré pour la synchronisation du foyer. SELF_HOSTING.md explique comment.",
        "es": "Este backend no está preparado para Sincronización del hogar. SELF_HOSTING.md explica cómo.",
        "pt": "Este backend não está configurado para a Sincronização da casa. O SELF_HOSTING.md explica como.",
        "it": "Questo backend non è configurato per Sincronizzazione della casa. SELF_HOSTING.md spiega come.",
        "ja": "このバックエンドは世帯の同期用に設定されていません。方法は SELF_HOSTING.md にあります。",
        "zh": "此后端未设置家庭同步。SELF_HOSTING.md 说明了方法。", "zh_Hant": "此後端未設定家庭同步。SELF_HOSTING.md 說明了方法。",
        "ar": "هذا الخادم الخلفي غير مُعدّ لمزامنة المنزل. يشرح SELF_HOSTING.md الطريقة.",
    },
    "householdSyncUnreachable": {
        "de": "Unter dieser Adresse war kein Supabase-Projekt erreichbar.",
        "fr": "Impossible de joindre un projet Supabase à cette adresse.",
        "es": "No se pudo conectar con un proyecto de Supabase en esta dirección.",
        "pt": "Não foi possível acessar um projeto Supabase neste endereço.",
        "it": "Impossibile raggiungere un progetto Supabase a questo indirizzo.",
        "ja": "このアドレスの Supabase プロジェクトに接続できませんでした。",
        "zh": "无法连接到此地址的 Supabase 项目。", "zh_Hant": "無法連線到此位址的 Supabase 專案。",
        "zh_Hant_HK": "無法連線到此地址的 Supabase 專案。", "ar": "تعذّر الوصول إلى مشروع Supabase على هذا العنوان.",
    },
    "householdSyncNeedsUpdate": {
        "de": "Dieses Backend muss aktualisiert werden.", "fr": "Ce back-end doit être mis à jour.",
        "es": "Este backend necesita actualizarse.", "pt": "Este backend precisa ser atualizado.",
        "it": "Questo backend va aggiornato.", "ja": "このバックエンドは更新が必要です。", "zh": "此后端需要更新。",
        "zh_Hant": "此後端需要更新。", "ar": "يحتاج هذا الخادم الخلفي إلى تحديث.",
    },
    "householdSyncNeedsUpdateOwn": {
        "de": "Führe supabase/deploy.sh migrations aus.", "fr": "Lancez supabase/deploy.sh migrations.",
        "es": "Ejecuta supabase/deploy.sh migrations.", "pt": "Execute supabase/deploy.sh migrations.",
        "it": "Esegui supabase/deploy.sh migrations.", "ja": "supabase/deploy.sh migrations を実行してください。",
        "zh": "请运行 supabase/deploy.sh migrations。", "zh_Hant": "請執行 supabase/deploy.sh migrations。",
        "ar": "شغّل supabase/deploy.sh migrations.",
    },
}

T.update({
    "householdSyncChangeBackendTitle": {
        "de": "Backend wechseln?", "fr": "Changer de back-end ?", "es": "¿Cambiar de backend?", "pt": "Trocar o backend?",
        "it": "Cambiare backend?", "ja": "バックエンドを変更しますか？", "zh": "更换后端？", "zh_Hant": "變更後端？",
        "ar": "تغيير الخادم الخلفي؟",
    },
    "householdSyncChangeBackendBody": {
        "de": "Dieses Gerät synchronisiert nicht mehr mit dem bisherigen Backend und behält seine Einrichtung. Dort wird nichts gelöscht.",
        "fr": "Cet appareil arrête de se synchroniser avec le back-end actuel et garde sa configuration. Rien n'y est supprimé.",
        "es": "Este dispositivo deja de sincronizarse con el backend actual y conserva su configuración. Allí no se borra nada.",
        "pt": "Este dispositivo deixa de sincronizar com o backend atual e mantém sua configuração. Nada é apagado lá.",
        "it": "Questo dispositivo smette di sincronizzarsi con il backend attuale e mantiene la sua configurazione. Lì non viene eliminato nulla.",
        "ja": "このデバイスは現在のバックエンドとの同期をやめ、設定はそのまま残ります。バックエンド側では何も削除されません。",
        "zh": "这台设备将停止与当前后端同步，并保留它的设置。那里的内容不会被删除。",
        "zh_Hant": "這台裝置將停止與目前的後端同步，並保留它的設定。那裡的內容不會被刪除。",
        "zh_Hant_HK": "這部裝置將停止與目前的後端同步，並保留它的設定。那裡的內容不會被刪除。",
        "ar": "يتوقف هذا الجهاز عن المزامنة مع الخادم الخلفي الحالي ويحتفظ بإعداده. لا يُحذف شيء هناك.",
    },
    "householdSyncJoinTitle": {
        "de": "Dieser Fernseher hat eine eigene Einrichtung", "fr": "Ce téléviseur a sa propre configuration",
        "es": "Este televisor tiene su propia configuración", "pt": "Esta TV tem sua própria configuração",
        "it": "Questo televisore ha una sua configurazione", "ja": "このテレビには独自の設定があります",
        "zh": "这台电视有自己的设置", "zh_Hant": "這台電視有自己的設定", "zh_Hant_HK": "這部電視有自己的設定",
        "ar": "لهذا التلفزيون إعداده الخاص",
    },
    "householdSyncJoinBody": {
        "de": "Dein Konto hat schon einen Haushalt. Wähle, welchen dieser Fernseher behält. So oder so kann Sicherung und Wiederherstellung es rückgängig machen.",
        "fr": "Votre compte a déjà un foyer. Choisissez celui que ce téléviseur garde. Dans les deux cas, Sauvegarde et restauration peut l'annuler.",
        "es": "Tu cuenta ya tiene un hogar. Elige cuál conserva este televisor. En cualquier caso, Copia de seguridad y restauración puede deshacerlo.",
        "pt": "Sua conta já tem uma casa. Escolha qual esta TV mantém. Em qualquer caso, Backup e restauração pode desfazer.",
        "it": "Il tuo account ha già una casa. Scegli quale tiene questo televisore. In entrambi i casi, Backup e ripristino può annullarlo.",
        "ja": "アカウントにはすでに世帯があります。このテレビに残す方を選んでください。どちらでも、バックアップと復元で元に戻せます。",
        "zh": "你的账户已经有一个家庭。请选择这台电视保留哪一个。无论哪种，都可以在备份与恢复中撤销。",
        "zh_Hant": "你的帳戶已經有一個家庭。請選擇這台電視保留哪一個。無論哪種，都可以在備份與還原中復原。",
        "zh_Hant_HK": "你的帳戶已經有一個家庭。請選擇這部電視保留哪一個。無論哪種，都可以在備份與還原中復原。",
        "ar": "يحتوي حسابك على منزل بالفعل. اختر أيهما يحتفظ به هذا التلفزيون. في الحالتين يمكن التراجع عنه من النسخ الاحتياطي والاستعادة.",
    },
    "householdSyncJoinAccount": {
        "de": "Haushalt aus deinem Konto verwenden", "fr": "Utiliser le foyer de votre compte",
        "es": "Usar el hogar de tu cuenta", "pt": "Usar a casa da sua conta", "it": "Usa la casa del tuo account",
        "ja": "アカウントの世帯を使う", "zh": "使用你账户中的家庭", "zh_Hant": "使用你帳戶中的家庭",
        "ar": "استخدام المنزل الموجود في حسابك",
    },
    "householdSyncJoinReplace": {
        "de": "Durch die Einrichtung dieses Fernsehers ersetzen", "fr": "Le remplacer par la configuration de ce téléviseur",
        "es": "Reemplazarlo por la configuración de este televisor", "pt": "Substituir pela configuração desta TV",
        "it": "Sostituiscila con la configurazione di questo televisore", "ja": "このテレビの設定で置き換える",
        "zh": "用这台电视的设置替换", "zh_Hant": "用這台電視的設定取代", "zh_Hant_HK": "用這部電視的設定取代",
        "ar": "استبداله بإعداد هذا التلفزيون",
    },
    "householdSyncJoinReplaceServer": {
        "de": "Durch die Einrichtung dieses Servers ersetzen", "fr": "Le remplacer par la configuration de ce serveur",
        "es": "Reemplazarlo por la configuración de este servidor", "pt": "Substituir pela configuração deste servidor",
        "it": "Sostituiscila con la configurazione di questo server", "ja": "このサーバーの設定で置き換える",
        "zh": "用这台服务器的设置替换", "zh_Hant": "用這台伺服器的設定取代", "zh_Hant_HK": "用這部伺服器的設定取代",
        "ar": "استبداله بإعداد هذا الخادم",
    },
    "householdSyncServerIntro": {
        "de": "Halte Profile, Sender und Einstellungen dieses Servers mit den Fernsehern des Haushalts auf demselben Stand. Die Konten des Servers und ihre Profile bleiben auf dem Server.",
        "fr": "Gardez les profils, chaînes et réglages de ce serveur à l'unisson avec les téléviseurs du foyer. Les comptes du serveur et leurs profils restent sur le serveur.",
        "es": "Mantén los perfiles, canales y ajustes de este servidor al día con los televisores del hogar. Las cuentas del servidor y sus perfiles se quedan en el servidor.",
        "pt": "Mantenha os perfis, canais e configurações deste servidor em sintonia com as TVs da casa. As contas do servidor e seus perfis ficam no servidor.",
        "it": "Mantieni profili, canali e impostazioni di questo server allineati con i televisori della casa. Gli account del server e i loro profili restano sul server.",
        "ja": "このサーバーのプロフィール、チャンネル、設定を世帯のテレビと同じ状態に保ちます。サーバーのアカウントとそのプロフィールの割り当てはサーバーに残ります。",
        "zh": "让这台服务器的个人资料、频道和设置与家庭的电视保持一致。服务器的账户及其个人资料分配留在服务器上。",
        "zh_Hant": "讓這台伺服器的設定檔、頻道和設定與家庭的電視保持一致。伺服器的帳戶及其設定檔指派留在伺服器上。",
        "zh_Hant_HK": "讓這部伺服器的個人檔案、頻道和設定與家庭的電視保持一致。伺服器的帳戶及其個人檔案指派留在伺服器上。",
        "ar": "اجعل الملفات الشخصية والقنوات والإعدادات على هذا الخادم متطابقة مع أجهزة تلفزيون المنزل. تبقى حسابات الخادم وملفاتها الشخصية على الخادم.",
    },
    "householdSyncSide": {
        "de": "{count, plural, =1{{profiles} · 1 Sender} other{{profiles} · {count} Sender}}",
        "fr": "{count, plural, =1{{profiles} · 1 chaîne} other{{profiles} · {count} chaînes}}",
        "es": "{count, plural, =1{{profiles} · 1 canal} other{{profiles} · {count} canales}}",
        "pt": "{count, plural, =1{{profiles} · 1 canal} other{{profiles} · {count} canais}}",
        "it": "{count, plural, =1{{profiles} · 1 canale} other{{profiles} · {count} canali}}",
        "ja": "{count, plural, other{{profiles} · {count} チャンネル}}",
        "zh": "{count, plural, other{{profiles} · {count} 个频道}}",
        "zh_Hant": "{count, plural, other{{profiles} · {count} 個頻道}}",
        "ar": "{count, plural, zero{" + iso("profiles") + " · لا قنوات} one{" + iso("profiles") + " · قناة واحدة} two{" + iso("profiles")
        + " · قناتان} few{" + iso("profiles") + " · {count} قنوات} many{" + iso("profiles") + " · {count} قناة} other{" + iso("profiles")
        + " · {count} قناة}}",
    },
    "householdSyncJoinUndoNote": {
        "de": "Rückgängig machen holt die Einrichtung dieses Fernsehers zurück und meldet ihn von Haushalts-Sync ab. Jedes Profil meldet sich dann wieder bei seinen Servern an.",
        "fr": "L'annulation rétablit la configuration de ce téléviseur et le déconnecte de la synchronisation du foyer. Chaque profil se reconnecte ensuite à ses serveurs.",
        "es": "Deshacerlo recupera la configuración de este televisor y cierra su sesión en Sincronización del hogar. Después cada perfil vuelve a iniciar sesión en sus servidores.",
        "pt": "Desfazer traz de volta a configuração desta TV e a desconecta da Sincronização da casa. Depois, cada perfil entra de novo nos seus servidores.",
        "it": "Annullare riporta la configurazione di questo televisore e lo disconnette da Sincronizzazione della casa. Poi ogni profilo accede di nuovo ai suoi server.",
        "ja": "元に戻すと、このテレビの設定が戻り、世帯の同期からサインアウトします。その後、各プロフィールがサーバーにもう一度サインインします。",
        "zh": "撤销后会恢复这台电视的设置，并退出家庭同步。之后每个个人资料需要重新登录它的服务器。",
        "zh_Hant": "復原後會還原這台電視的設定，並登出家庭同步。之後每個設定檔需要重新登入它的伺服器。",
        "zh_Hant_HK": "復原後會還原這部電視的設定，並登出家庭同步。之後每個個人檔案需要重新登入它的伺服器。",
        "ar": "يعيد التراجع إعداد هذا التلفزيون ويسجّل خروجه من مزامنة المنزل. بعدها يسجّل كل ملف شخصي الدخول إلى خوادمه مجددًا.",
    },
    "householdSyncSignedInAs": {
        "de": "Angemeldet als {email}", "fr": "Connecté en tant que {email}", "es": "Sesión iniciada como {email}",
        "pt": "Conectado como {email}", "it": "Accesso effettuato come {email}", "ja": "{email} でサインイン中",
        "zh": "已登录为 {email}", "zh_Hant": "已登入為 {email}", "ar": "تم تسجيل الدخول باسم " + iso("email"),
    },
    "householdSyncSynced": {
        "de": "Synchronisiert {when}", "fr": "Synchronisé {when}", "es": "Sincronizado {when}", "pt": "Sincronizado {when}",
        "it": "Sincronizzato {when}", "ja": "同期済み（{when}）", "zh": "已同步（{when}）", "zh_Hant": "已同步（{when}）",
        "ar": "تمت المزامنة " + iso("when"),
    },
    "householdSyncNotYet": {
        "de": "Noch nicht synchronisiert", "fr": "Pas encore synchronisé", "es": "Aún no sincronizado",
        "pt": "Ainda não sincronizado", "it": "Non ancora sincronizzato", "ja": "まだ同期していません", "zh": "尚未同步",
        "zh_Hant": "尚未同步", "ar": "لم تتم المزامنة بعد",
    },
    "householdSyncSending": {
        "de": "{count, plural, =1{1 Änderung wird gesendet…} other{{count} Änderungen werden gesendet…}}",
        "fr": "{count, plural, =1{Envoi de 1 changement…} other{Envoi de {count} changements…}}",
        "es": "{count, plural, =1{Enviando 1 cambio…} other{Enviando {count} cambios…}}",
        "pt": "{count, plural, =1{Enviando 1 alteração…} other{Enviando {count} alterações…}}",
        "it": "{count, plural, =1{Invio di 1 modifica…} other{Invio di {count} modifiche…}}",
        "ja": "{count, plural, other{{count} 件の変更を送信しています…}}",
        "zh": "{count, plural, other{正在发送 {count} 项更改…}}", "zh_Hant": "{count, plural, other{正在傳送 {count} 項變更…}}",
        "ar": "{count, plural, zero{لا تغييرات للإرسال} one{جارٍ إرسال تغيير واحد…} two{جارٍ إرسال تغييرين…} few{جارٍ إرسال {count} تغييرات…} many{جارٍ إرسال {count} تغييرًا…} other{جارٍ إرسال {count} تغيير…}}",
    },
    "householdSyncCantReach": {
        "de": "Das Backend ist nicht erreichbar. {count, plural, =0{Nichts wartet.} =1{1 Änderung wird gesendet, sobald es wieder da ist.} other{{count} Änderungen werden gesendet, sobald es wieder da ist.}}",
        "fr": "Impossible de joindre le back-end. {count, plural, =0{Rien n'est en attente.} =1{1 changement sera envoyé à son retour.} other{{count} changements seront envoyés à son retour.}}",
        "es": "No se puede conectar con el backend. {count, plural, =0{No hay nada pendiente.} =1{1 cambio se enviará cuando vuelva.} other{{count} cambios se enviarán cuando vuelva.}}",
        "pt": "Não é possível acessar o backend. {count, plural, =0{Nada está esperando.} =1{1 alteração será enviada quando ele voltar.} other{{count} alterações serão enviadas quando ele voltar.}}",
        "it": "Impossibile raggiungere il backend. {count, plural, =0{Nulla è in attesa.} =1{1 modifica sarà inviata quando torna.} other{{count} modifiche saranno inviate quando torna.}}",
        "ja": "バックエンドに接続できません。{count, plural, =0{待機中の変更はありません。} other{接続が戻ると {count} 件の変更を送信します。}}",
        "zh": "无法连接后端。{count, plural, =0{没有待发送的内容。} other{恢复连接后将发送 {count} 项更改。}}",
        "zh_Hant": "無法連線後端。{count, plural, =0{沒有待傳送的內容。} other{恢復連線後將傳送 {count} 項變更。}}",
        "ar": "تعذّر الوصول إلى الخادم الخلفي. {count, plural, zero{لا شيء بانتظار الإرسال.} one{سيُرسل تغيير واحد عند عودته.} two{سيُرسل تغييران عند عودته.} few{ستُرسل {count} تغييرات عند عودته.} many{سيُرسل {count} تغييرًا عند عودته.} other{سيُرسل {count} تغيير عند عودته.}}",
    },
    "householdSyncFullFiles": {
        "de": "Haushalts-Sync ist voll: Logos und Dateien.", "fr": "La synchronisation du foyer est pleine : logos et fichiers.",
        "es": "Sincronización del hogar está llena: logotipos y archivos.", "pt": "A Sincronização da casa está cheia: logotipos e arquivos.",
        "it": "Sincronizzazione della casa è piena: loghi e file.", "ja": "世帯の同期の容量がいっぱいです：ロゴとファイル。",
        "zh": "家庭同步已满：台标和文件。", "zh_Hant": "家庭同步已滿：台標和檔案。", "ar": "مزامنة المنزل ممتلئة: الشعارات والملفات.",
    },
    "householdSyncFullRecords": {
        "de": "Haushalts-Sync ist voll: Sender und Einstellungen.", "fr": "La synchronisation du foyer est pleine : chaînes et réglages.",
        "es": "Sincronización del hogar está llena: canales y ajustes.", "pt": "A Sincronização da casa está cheia: canais e configurações.",
        "it": "Sincronizzazione della casa è piena: canali e impostazioni.", "ja": "世帯の同期の容量がいっぱいです：チャンネルと設定。",
        "zh": "家庭同步已满：频道和设置。", "zh_Hant": "家庭同步已滿：頻道和設定。", "ar": "مزامنة المنزل ممتلئة: القنوات والإعدادات.",
    },
    "householdSyncFullDevices": {
        "de": "Dieser Haushalt hat 10 Geräte. Entferne zuerst eins unter Geräte.",
        "fr": "Ce foyer a 10 appareils. Retirez-en d'abord un dans Appareils.",
        "es": "Este hogar tiene 10 dispositivos. Quita uno primero en Dispositivos.",
        "pt": "Esta casa tem 10 dispositivos. Remova um primeiro em Dispositivos.",
        "it": "Questa casa ha 10 dispositivi. Rimuovine prima uno in Dispositivi.",
        "ja": "この世帯には 10 台のデバイスがあります。先に「デバイス」で 1 台削除してください。",
        "zh": "这个家庭已有 10 台设备。请先在“设备”中移除一台。", "zh_Hant": "這個家庭已有 10 台裝置。請先在「裝置」中移除一台。",
        "zh_Hant_HK": "這個家庭已有 10 部裝置。請先在「裝置」中移除一部。",
        "ar": "يحتوي هذا المنزل على 10 أجهزة. أزل جهازًا من الأجهزة أولًا.",
    },
    "householdSyncWaitingUndo": {
        "de": "Änderungen von einem anderen Gerät warten: Es konnte vorher kein Rückgängig-Punkt gespeichert werden.",
        "fr": "Des changements d'un autre appareil attendent : aucun point d'annulation n'a pu être enregistré avant.",
        "es": "Hay cambios de otro dispositivo en espera: no se pudo guardar antes un punto para deshacer.",
        "pt": "Há alterações de outro dispositivo esperando: não foi possível salvar antes um ponto para desfazer.",
        "it": "Ci sono modifiche da un altro dispositivo in attesa: non è stato possibile salvare prima un punto di annullamento.",
        "ja": "別のデバイスからの変更が待機中です：先に元に戻すポイントを保存できませんでした。",
        "zh": "来自另一台设备的更改正在等待：无法先保存撤销点。", "zh_Hant": "來自另一台裝置的變更正在等待：無法先儲存復原點。",
        "zh_Hant_HK": "來自另一部裝置的變更正在等待：無法先儲存復原點。",
        "ar": "توجد تغييرات من جهاز آخر بانتظار التطبيق: تعذّر حفظ نقطة تراجع أولًا.",
    },
    "householdSyncSignedOutRefused": {
        "de": "Abgemeldet. Melde dich wieder an, um weiter zu synchronisieren.",
        "fr": "Déconnecté. Reconnectez-vous pour continuer la synchronisation.",
        "es": "Sesión cerrada. Vuelve a iniciar sesión para seguir sincronizando.",
        "pt": "Desconectado. Entre novamente para continuar sincronizando.",
        "it": "Disconnesso. Accedi di nuovo per continuare a sincronizzare.",
        "ja": "サインアウトしました。同期を続けるにはもう一度サインインしてください。",
        "zh": "已退出登录。请重新登录以继续同步。", "zh_Hant": "已登出。請重新登入以繼續同步。",
        "ar": "تم تسجيل الخروج. سجّل الدخول مجددًا لمتابعة المزامنة.",
    },
    "householdSyncRemoved": {
        "de": "Dieses Gerät wurde aus Haushalts-Sync entfernt. Seine Einrichtung bleibt erhalten.",
        "fr": "Cet appareil a été retiré de la synchronisation du foyer. Sa configuration est conservée.",
        "es": "Este dispositivo se quitó de Sincronización del hogar. Su configuración se conserva.",
        "pt": "Este dispositivo foi removido da Sincronização da casa. Sua configuração é mantida.",
        "it": "Questo dispositivo è stato rimosso da Sincronizzazione della casa. La sua configurazione resta.",
        "ja": "このデバイスは世帯の同期から削除されました。設定はそのまま残ります。",
        "zh": "这台设备已从家庭同步中移除。它的设置会保留。", "zh_Hant": "這台裝置已從家庭同步中移除。它的設定會保留。",
        "zh_Hant_HK": "這部裝置已從家庭同步中移除。它的設定會保留。",
        "ar": "أُزيل هذا الجهاز من مزامنة المنزل. يبقى إعداده كما هو.",
    },
    "householdSyncSyncNow": {
        "de": "Jetzt synchronisieren", "fr": "Synchroniser maintenant", "es": "Sincronizar ahora", "pt": "Sincronizar agora",
        "it": "Sincronizza ora", "ja": "今すぐ同期", "zh": "立即同步", "zh_Hant": "立即同步", "ar": "المزامنة الآن",
    },
    "householdSyncDevices": {
        "de": "Geräte", "fr": "Appareils", "es": "Dispositivos", "pt": "Dispositivos", "it": "Dispositivi", "ja": "デバイス",
        "zh": "设备", "zh_Hant": "裝置", "ar": "الأجهزة",
    },
    "householdSyncThisDevice": {
        "de": "Dieses Gerät", "fr": "Cet appareil", "es": "Este dispositivo", "pt": "Este dispositivo", "it": "Questo dispositivo",
        "ja": "このデバイス", "zh": "本设备", "zh_Hant": "本裝置", "ar": "هذا الجهاز",
    },
    "householdSyncLastSynced": {
        "de": "Zuletzt synchronisiert {when}", "fr": "Dernière synchronisation {when}", "es": "Última sincronización {when}",
        "pt": "Última sincronização {when}", "it": "Ultima sincronizzazione {when}", "ja": "最終同期：{when}",
        "zh": "上次同步：{when}", "zh_Hant": "上次同步：{when}", "ar": "آخر مزامنة " + iso("when"),
    },
    "householdSyncKindTv": {
        "de": "Android TV", "fr": "Android TV", "es": "Android TV", "pt": "Android TV", "it": "Android TV", "ja": "Android TV",
        "zh": "Android TV", "zh_Hant": "Android TV", "ar": "Android TV",
    },
    "householdSyncKindPhone": {
        "de": "Handy", "fr": "Téléphone", "es": "Teléfono", "pt": "Celular", "it": "Telefono", "ja": "スマートフォン",
        "zh": "手机", "zh_Hant": "手機", "ar": "هاتف",
    },
    "householdSyncKindLinux": {
        "de": "Linux", "fr": "Linux", "es": "Linux", "pt": "Linux", "it": "Linux", "ja": "Linux", "zh": "Linux",
        "zh_Hant": "Linux", "ar": "Linux",
    },
    "householdSyncKindServer": {
        "de": "Docker-Server", "fr": "Serveur Docker", "es": "Servidor Docker", "pt": "Servidor Docker", "it": "Server Docker",
        "ja": "Docker サーバー", "zh": "Docker 服务器", "zh_Hant": "Docker 伺服器", "ar": "خادم Docker",
    },
    "householdSyncRemoveTitle": {
        "de": "{name} entfernen?", "fr": "Retirer {name} ?", "es": "¿Quitar {name}?", "pt": "Remover {name}?",
        "it": "Rimuovere {name}?", "ja": "{name} を削除しますか？", "zh": "移除 {name}？", "zh_Hant": "移除 {name}？",
        "ar": "إزالة " + iso("name") + "؟",
    },
    "householdSyncRemoveBody": {
        "de": "Es hört bei seiner nächsten Verbindung auf zu synchronisieren und behält seine Einrichtung.",
        "fr": "Il arrête de se synchroniser à sa prochaine connexion et garde sa configuration.",
        "es": "Dejará de sincronizarse la próxima vez que se conecte y conservará su configuración.",
        "pt": "Ele para de sincronizar na próxima conexão e mantém sua configuração.",
        "it": "Smette di sincronizzarsi alla prossima connessione e mantiene la sua configurazione.",
        "ja": "次に接続したときに同期をやめ、設定はそのまま残ります。",
        "zh": "它会在下次连接时停止同步，并保留它的设置。", "zh_Hant": "它會在下次連線時停止同步，並保留它的設定。",
        "ar": "يتوقف عن المزامنة في المرة القادمة التي يتصل فيها، ويحتفظ بإعداده.",
    },
    "householdSyncSignOutTitle": {
        "de": "Von Haushalts-Sync abmelden?", "fr": "Se déconnecter de la synchronisation du foyer ?",
        "es": "¿Cerrar sesión en Sincronización del hogar?", "pt": "Sair da Sincronização da casa?",
        "it": "Uscire da Sincronizzazione della casa?", "ja": "世帯の同期からサインアウトしますか？", "zh": "退出家庭同步？",
        "zh_Hant": "登出家庭同步？", "ar": "تسجيل الخروج من مزامنة المنزل؟",
    },
    "householdSyncSignOutBody": {
        "de": "Dieses Gerät hört auf zu synchronisieren und behält seine Einrichtung. Die anderen Geräte des Haushalts synchronisieren weiter.",
        "fr": "Cet appareil arrête la synchronisation et garde sa configuration. Les autres appareils du foyer continuent.",
        "es": "Este dispositivo deja de sincronizarse y conserva su configuración. Los demás dispositivos del hogar siguen sincronizándose.",
        "pt": "Este dispositivo para de sincronizar e mantém sua configuração. Os outros dispositivos da casa continuam sincronizando.",
        "it": "Questo dispositivo smette di sincronizzarsi e mantiene la sua configurazione. Gli altri dispositivi della casa continuano.",
        "ja": "このデバイスは同期をやめ、設定はそのまま残ります。世帯のほかのデバイスは同期を続けます。",
        "zh": "这台设备将停止同步并保留它的设置。家庭中的其他设备会继续同步。",
        "zh_Hant": "這台裝置將停止同步並保留它的設定。家庭中的其他裝置會繼續同步。",
        "zh_Hant_HK": "這部裝置將停止同步並保留它的設定。家庭中的其他裝置會繼續同步。",
        "ar": "يتوقف هذا الجهاز عن المزامنة ويحتفظ بإعداده. تستمر أجهزة المنزل الأخرى في المزامنة.",
    },
    "householdSyncSignOutWaiting": {
        "de": "{count, plural, =1{1 hier gemachte Änderung wurde noch nicht gesendet und geht verloren.} other{{count} hier gemachte Änderungen wurden noch nicht gesendet und gehen verloren.}}",
        "fr": "{count, plural, =1{1 changement fait ici n'a pas été envoyé et sera perdu.} other{{count} changements faits ici n'ont pas été envoyés et seront perdus.}}",
        "es": "{count, plural, =1{1 cambio hecho aquí no se ha enviado y se perderá.} other{{count} cambios hechos aquí no se han enviado y se perderán.}}",
        "pt": "{count, plural, =1{1 alteração feita aqui não foi enviada e será perdida.} other{{count} alterações feitas aqui não foram enviadas e serão perdidas.}}",
        "it": "{count, plural, =1{1 modifica fatta qui non è stata inviata e andrà persa.} other{{count} modifiche fatte qui non sono state inviate e andranno perse.}}",
        "ja": "{count, plural, other{ここで行った {count} 件の変更はまだ送信されておらず、失われます。}}",
        "zh": "{count, plural, other{在这里做的 {count} 项更改尚未发送，将会丢失。}}",
        "zh_Hant": "{count, plural, other{在這裡做的 {count} 項變更尚未傳送，將會遺失。}}",
        "ar": "{count, plural, zero{لا تغييرات بانتظار الإرسال.} one{لم يُرسل تغيير واحد أُجري هنا وسيُفقد.} two{لم يُرسل تغييران أُجريا هنا وسيُفقدان.} few{لم تُرسل {count} تغييرات أُجريت هنا وستُفقد.} many{لم يُرسل {count} تغييرًا أُجري هنا وستُفقد.} other{لم يُرسل {count} تغيير أُجري هنا وستُفقد.}}",
    },
    "householdSyncDelete": {
        "de": "Haushaltsdaten löschen", "fr": "Supprimer les données du foyer", "es": "Borrar los datos del hogar",
        "pt": "Apagar os dados da casa", "it": "Elimina i dati della casa", "ja": "世帯のデータを削除", "zh": "删除家庭数据",
        "zh_Hant": "刪除家庭資料", "ar": "حذف بيانات المنزل",
    },
    "householdSyncDeleteTitle": {
        "de": "Haushaltsdaten löschen?", "fr": "Supprimer les données du foyer ?", "es": "¿Borrar los datos del hogar?",
        "pt": "Apagar os dados da casa?", "it": "Eliminare i dati della casa?", "ja": "世帯のデータを削除しますか？",
        "zh": "删除家庭数据？", "zh_Hant": "刪除家庭資料？", "ar": "حذف بيانات المنزل؟",
    },
    "householdSyncDeleteBody": {
        "de": "Dadurch werden Profile, Sender, Einstellungen, Wiedergabestand, Logos und Geräte des Haushalts vom Backend gelöscht. Jedes Gerät wird von Haushalts-Sync abgemeldet und behält seine eigene Einrichtung.",
        "fr": "Les profils, chaînes, réglages, états de visionnage, logos et appareils du foyer seront supprimés du back-end. Chaque appareil est déconnecté de la synchronisation du foyer et garde sa propre configuration.",
        "es": "Se borrarán del backend los perfiles, canales, ajustes, estado de reproducción, logotipos y dispositivos del hogar. Cada dispositivo cierra sesión en Sincronización del hogar y conserva su propia configuración.",
        "pt": "Isto apaga do backend os perfis, canais, configurações, progresso de reprodução, logotipos e dispositivos da casa. Cada dispositivo sai da Sincronização da casa e mantém sua própria configuração.",
        "it": "Questo elimina dal backend profili, canali, impostazioni, stato di visione, loghi e dispositivi della casa. Ogni dispositivo esce da Sincronizzazione della casa e mantiene la sua configurazione.",
        "ja": "世帯のプロフィール、チャンネル、設定、視聴状況、ロゴ、デバイスをバックエンドから削除します。各デバイスは世帯の同期からサインアウトし、それぞれの設定は残ります。",
        "zh": "这会从后端删除家庭的个人资料、频道、设置、观看进度、台标和设备。每台设备都会退出家庭同步，并保留自己的设置。",
        "zh_Hant": "這會從後端刪除家庭的設定檔、頻道、設定、觀看進度、台標和裝置。每台裝置都會登出家庭同步，並保留自己的設定。",
        "zh_Hant_HK": "這會從後端刪除家庭的個人檔案、頻道、設定、觀看進度、台標和裝置。每部裝置都會登出家庭同步，並保留自己的設定。",
        "ar": "يحذف هذا من الخادم الخلفي الملفات الشخصية والقنوات والإعدادات وحالة المشاهدة والشعارات والأجهزة الخاصة بالمنزل. يُسجَّل خروج كل جهاز من مزامنة المنزل ويحتفظ بإعداده الخاص.",
    },
    "householdSyncDeleted": {
        "de": "Haushaltsdaten gelöscht. Jedes Gerät behält seine eigene Einrichtung.",
        "fr": "Données du foyer supprimées. Chaque appareil garde sa propre configuration.",
        "es": "Datos del hogar borrados. Cada dispositivo conserva su propia configuración.",
        "pt": "Dados da casa apagados. Cada dispositivo mantém sua própria configuração.",
        "it": "Dati della casa eliminati. Ogni dispositivo mantiene la sua configurazione.",
        "ja": "世帯のデータを削除しました。各デバイスの設定はそのまま残ります。",
        "zh": "家庭数据已删除。每台设备都保留自己的设置。", "zh_Hant": "家庭資料已刪除。每台裝置都保留自己的設定。",
        "zh_Hant_HK": "家庭資料已刪除。每部裝置都保留自己的設定。", "ar": "حُذفت بيانات المنزل. يحتفظ كل جهاز بإعداده الخاص.",
    },
    "householdSyncJustNow": {
        "de": "gerade eben", "fr": "à l'instant", "es": "ahora mismo", "pt": "agora mesmo", "it": "proprio ora", "ja": "たった今",
        "zh": "刚刚", "zh_Hant": "剛剛", "ar": "الآن",
    },
    "householdSyncMinutesAgo": {
        "de": "{count, plural, =1{vor 1 Minute} other{vor {count} Minuten}}",
        "fr": "{count, plural, =1{il y a 1 minute} other{il y a {count} minutes}}",
        "es": "{count, plural, =1{hace 1 minuto} other{hace {count} minutos}}",
        "pt": "{count, plural, =1{há 1 minuto} other{há {count} minutos}}",
        "it": "{count, plural, =1{1 minuto fa} other{{count} minuti fa}}",
        "ja": "{count, plural, other{{count} 分前}}", "zh": "{count, plural, other{{count} 分钟前}}",
        "zh_Hant": "{count, plural, other{{count} 分鐘前}}",
        "ar": "{count, plural, zero{الآن} one{قبل دقيقة} two{قبل دقيقتين} few{قبل {count} دقائق} many{قبل {count} دقيقة} other{قبل {count} دقيقة}}",
    },
    "householdSyncHoursAgo": {
        "de": "{count, plural, =1{vor 1 Stunde} other{vor {count} Stunden}}",
        "fr": "{count, plural, =1{il y a 1 heure} other{il y a {count} heures}}",
        "es": "{count, plural, =1{hace 1 hora} other{hace {count} horas}}",
        "pt": "{count, plural, =1{há 1 hora} other{há {count} horas}}",
        "it": "{count, plural, =1{1 ora fa} other{{count} ore fa}}",
        "ja": "{count, plural, other{{count} 時間前}}", "zh": "{count, plural, other{{count} 小时前}}",
        "zh_Hant": "{count, plural, other{{count} 小時前}}",
        "ar": "{count, plural, zero{الآن} one{قبل ساعة} two{قبل ساعتين} few{قبل {count} ساعات} many{قبل {count} ساعة} other{قبل {count} ساعة}}",
    },
})


def main():
    root = os.path.join(os.path.dirname(__file__), "..", "lib", "l10n")
    en = json.load(open(os.path.join(root, "app_en.arb"), encoding="utf-8"))
    missing = [k for k in T if k not in en]
    untranslated = [k for k in en if k.startswith("householdSync") and k not in T]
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
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.write("\n")
    print(f"{len(T)} strings in {len(LANGS)} languages")


if __name__ == "__main__":
    sys.exit(main())
